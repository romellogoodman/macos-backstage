---
title: See every connection and its byte counts, like nettop
framework: NetworkStatistics
blurb: Subscribe to the kernel's connection table and read per-connection, per-process bytes in and out. No root needed.
area: networking-wireless
tested: 27.2.1
status: works
sample: NetworkStatistics/main.m
sideEffects: None on the network. The sample opens one loopback TCP connection to itself (127.0.0.1) to test its own numbers.
---

`nettop` shows live connection statistics from the kernel. NetworkStatistics is a library that exposes the same kind of data (this guide didn't check whether `nettop` itself uses it). It lists every TCP and UDP flow with the owning process, the interface it uses and cumulative bytes and packets in each direction.

The framework has two APIs: C functions named `NStatManager…`, and Objective-C classes. The sample uses the classes, because their signatures are recoverable from the type encodings. It runs as a normal user.

## How it works

1. Make a delegate that implements `statisticsManager:didAddSource:` (and the other two methods of `NWStatisticsManagerDelegate`).
2. Create `NWStatisticsManager` with `initWithQueue:` and set the delegate.
3. Call `addAllTCP:` and `addAllUDP:` with `0` for the event mask. Both return `YES`.
4. Wait a moment. Each existing connection arrives as a source through `didAddSource:`. The sample saw dozens within 2 seconds.
5. Call `queryAll:` with a block. When the block runs, the snapshots are fresh. Without a refresh you get stale counters.
6. Read `currentSnapshot` on each source. TCP sources give an `NWSTCPSnapshot`, UDP an `NWSUDPSnapshot`. Read their properties with key-value coding: `processName`, `processID`, `rxBytes`, `txBytes`, `rxPackets`, `interfaceLoopback`, `interfaceWifi`, `remoteAddress`.
7. Call `invalidate` when you're done.

## Checking that it counts correctly

The sample opens a listener on 127.0.0.1, connects to it from the same process and sends known amounts. It then looks for its own process ID on loopback sources:

- after sending 4,000 bytes and calling `queryAll:`, the client side reads 4,000 sent and the server side 4,000 received;
- after another 60,000 bytes and a second `queryAll:`, the totals are 64,000, so the delta is exactly +60,000.

So the numbers are exact, and `queryAll:` updates them.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `NWStatisticsManager` `initWithQueue:` | Create a manager that delivers callbacks on your queue |
| `addAllTCP:` / `addAllUDP:` | Subscribe to every TCP / UDP flow |
| `queryAll:` | Refresh all sources, then run your block |
| `NWStatisticsSource` `currentSnapshot` | Current numbers for one flow |
| `NWSSnapshot` `rxBytes`, `txBytes`, `rxPackets`, `txPackets` | Cumulative counters |
| `NWSProtocolSnapshot` `processName`, `processID`, `interfaceWifi`, `interfaceLoopback` | Who owns the flow, and which interface type it used |
| `NWSTCPSnapshot` `rttAverage`, `txRetransmittedBytes`, `congestionAlgorithm` | TCP detail (described from names, not run) |
| `NStatManagerCreate`, `NStatManagerAddAllTCP` | The C interface (not run; signatures not recovered) |

## Example output

```
subscribed: tcp yes, udp yes
own loopback flows: 3
sent 4000 then 60000 bytes through a loopback pair
after first refresh:  sent 4000, received 4000
after second refresh: sent 64000, received 64000
change: sent +60000, received +60000
sources: <n> tcp, <n> udp, <n> process(es)
process                   flows     rx bytes     tx bytes
<process>                    <n>         <n>         <n>
<process>                    <n>         <n>         <n>
```

The last table is the top five processes by total bytes. Process names, counts and sizes depend on what is running.

## Caveats

- The sample showed other processes' flows to an unprivileged process, without any prompt. That is what this Mac did. Behaviour under a managed or restricted configuration wasn't tested.
- `remoteAddress` is a raw `sockaddr` in an `NSData`. The sample doesn't decode it, so nothing here shows addresses.
- `TCPState` read as `0` for established connections in a quick check. Don't rely on it until you've verified it yourself.
- Counters are per flow and cumulative since the flow started. For rates, take two snapshots and subtract.
- A source that disappears reaches your delegate as `statisticsManager:didRemoveSource:`, but the sample never exercised that.
