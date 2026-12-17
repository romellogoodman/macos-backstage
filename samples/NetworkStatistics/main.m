// List live TCP/UDP connections with per-process byte counts (like nettop) using NetworkStatistics' NWStatisticsManager,
// and prove the numbers are real by moving a known amount of data over a loopback socket pair inside this process.
// Read-only: it only observes the kernel's connection table. The test traffic stays on 127.0.0.1.
// Build: clang -fobjc-arc -framework Foundation main.m -o netstat && ./netstat
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <unistd.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>

// Private interface, declared locally. Signatures come from the type encodings in the framework data.
@interface NWStatisticsManager : NSObject
- (instancetype)initWithQueue:(dispatch_queue_t)queue;
- (void)setDelegate:(id)delegate;
- (BOOL)addAllTCP:(uint64_t)events;
- (BOOL)addAllUDP:(uint64_t)events;
- (void)queryAll:(void (^)(void))completion;
- (void)invalidate;
@end

// The delegate protocol is NWStatisticsManagerDelegate; we only keep the sources it hands us.
@interface Collector : NSObject
@property NSMutableArray *sources;
@end
@implementation Collector
- (void)statisticsManager:(id)m didAddSource:(id)source { @synchronized (self) { [self.sources addObject:source]; } }
- (void)statisticsManager:(id)m didRemoveSource:(id)source {}
- (void)statisticsManager:(id)m didReceiveDirectSystemInformation:(id)info {}
- (NSArray *)snapshotOfSources { @synchronized (self) { return [self.sources copy]; } }
@end

static void refresh(NWStatisticsManager *mgr) {
  dispatch_semaphore_t done = dispatch_semaphore_create(0);
  [mgr queryAll:^{ dispatch_semaphore_signal(done); }];
  dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
}

// Bytes this process has sent and received on loopback TCP connections, according to NetworkStatistics.
static void ownLoopback(Collector *c, pid_t me, unsigned long long *rx, unsigned long long *tx, int *flows) {
  *rx = *tx = 0; *flows = 0;
  for (id source in [c snapshotOfSources]) {
    id snap = [source performSelector:@selector(currentSnapshot)];
    if (![snap respondsToSelector:@selector(processID)]) continue;
    if ([[snap valueForKey:@"processID"] intValue] != me) continue;
    if (![[snap valueForKey:@"interfaceLoopback"] boolValue]) continue;
    if (![NSStringFromClass([snap class]) isEqualToString:@"NWSTCPSnapshot"]) continue;
    (*flows)++;
    *rx += [[snap valueForKey:@"rxBytes"] unsignedLongLongValue];
    *tx += [[snap valueForKey:@"txBytes"] unsignedLongLongValue];
  }
}

int main(void) {
  @autoreleasepool {
    setvbuf(stdout, NULL, _IOLBF, 0);
    if (!dlopen("/System/Library/PrivateFrameworks/NetworkStatistics.framework/NetworkStatistics", RTLD_NOW)) {
      printf("could not load NetworkStatistics\n");
      return 1;
    }

    // A connected loopback pair: a listener on an ephemeral port, one client, one accepted server side.
    int ls = socket(AF_INET, SOCK_STREAM, 0);
    struct sockaddr_in a = { .sin_len = sizeof a, .sin_family = AF_INET, .sin_addr.s_addr = htonl(INADDR_LOOPBACK) };
    bind(ls, (void *)&a, sizeof a);
    socklen_t al = sizeof a;
    getsockname(ls, (void *)&a, &al);
    listen(ls, 1);
    int cs = socket(AF_INET, SOCK_STREAM, 0);
    connect(cs, (void *)&a, sizeof a);
    int ss = accept(ls, NULL, NULL);
    if (cs < 0 || ss < 0) { printf("loopback setup failed\n"); return 1; }

    dispatch_queue_t queue = dispatch_queue_create("netstat.sample", DISPATCH_QUEUE_SERIAL);
    Collector *collector = [Collector new];
    collector.sources = [NSMutableArray array];
    NWStatisticsManager *mgr = [[NSClassFromString(@"NWStatisticsManager") alloc] initWithQueue:queue];
    mgr.delegate = collector;
    BOOL tcp = [mgr addAllTCP:0], udp = [mgr addAllUDP:0];
    printf("subscribed: tcp %s, udp %s\n", tcp ? "yes" : "no", udp ? "yes" : "no");
    sleep(2); // existing connections arrive as didAddSource callbacks

    // Send a known amount, refresh, read; send more, refresh, read again.
    char *buf = calloc(1, 100000);
    pid_t me = getpid();
    unsigned long long rx0, tx0, rx1, tx1; int f0, f1;
    send(cs, buf, 4000, 0);
    for (int got = 0; got < 4000;) got += (int)recv(ss, buf, 4000 - got, 0);
    refresh(mgr);
    ownLoopback(collector, me, &rx0, &tx0, &f0);
    send(cs, buf, 60000, 0);
    for (int got = 0; got < 60000;) got += (int)recv(ss, buf, 60000 - got, 0);
    refresh(mgr);
    ownLoopback(collector, me, &rx1, &tx1, &f1);
    printf("own loopback flows: %d\n", f1);
    printf("sent 4000 then 60000 bytes through a loopback pair\n");
    printf("after first refresh:  sent %llu, received %llu\n", tx0, rx0);
    printf("after second refresh: sent %llu, received %llu\n", tx1, rx1);
    printf("change: sent +%llu, received +%llu\n", tx1 - tx0, rx1 - rx0);

    // The nettop-style view: every TCP and UDP source on the machine, grouped by process.
    NSMutableDictionary *byProcess = [NSMutableDictionary dictionary];
    int tcpCount = 0, udpCount = 0;
    for (id source in [collector snapshotOfSources]) {
      id snap = [source performSelector:@selector(currentSnapshot)];
      NSString *cls = NSStringFromClass([snap class]);
      if ([cls isEqualToString:@"NWSTCPSnapshot"]) tcpCount++;
      else if ([cls isEqualToString:@"NWSUDPSnapshot"]) udpCount++;
      else continue;
      NSString *name = [snap valueForKey:@"processName"] ?: @"?";
      NSMutableArray *agg = byProcess[name] ?: (byProcess[name] = [NSMutableArray arrayWithObjects:@0, @0ULL, @0ULL, nil]);
      agg[0] = @([agg[0] intValue] + 1);
      agg[1] = @([agg[1] unsignedLongLongValue] + [[snap valueForKey:@"rxBytes"] unsignedLongLongValue]);
      agg[2] = @([agg[2] unsignedLongLongValue] + [[snap valueForKey:@"txBytes"] unsignedLongLongValue]);
    }
    printf("sources: %d tcp, %d udp, %lu process(es)\n", tcpCount, udpCount, (unsigned long)byProcess.count);
    NSArray *top = [byProcess keysSortedByValueUsingComparator:^NSComparisonResult(NSArray *x, NSArray *y) {
      unsigned long long bx = [x[1] unsignedLongLongValue] + [x[2] unsignedLongLongValue], by = [y[1] unsignedLongLongValue] + [y[2] unsignedLongLongValue];
      return bx < by ? NSOrderedDescending : bx > by ? NSOrderedAscending : NSOrderedSame;
    }];
    printf("%-24s %6s %12s %12s\n", "process", "flows", "rx bytes", "tx bytes");
    for (NSString *name in [top subarrayWithRange:NSMakeRange(0, MIN(5, top.count))]) {
      NSArray *agg = byProcess[name];
      printf("%-24s %6d %12llu %12llu\n", name.UTF8String, [agg[0] intValue], [agg[1] unsignedLongLongValue], [agg[2] unsignedLongLongValue]);
    }

    [mgr invalidate];
    close(cs); close(ss); close(ls);
  }
  return 0;
}
