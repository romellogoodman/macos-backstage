// Ask AppleSystemInfo for the names "About This Mac" shows.
// Run: swift main.swift
import Foundation

let asi = dlopen("/System/Library/PrivateFrameworks/AppleSystemInfo.framework/AppleSystemInfo", RTLD_NOW)

typealias CopyString = @convention(c) () -> Unmanaged<CFString>?
typealias CopyModelName = @convention(c) (Bool) -> Unmanaged<CFString>?
typealias MemorySize = @convention(c) () -> UInt64

let modelName = unsafeBitCast(dlsym(asi, "ASI_CopyComputerModelName"), to: CopyModelName.self)
let cpuKind = unsafeBitCast(dlsym(asi, "ASI_CopyCPUKind"), to: CopyString.self)
let ramDescription = unsafeBitCast(dlsym(asi, "ASI_CopyCurrentRAMDescription"), to: CopyString.self)
let memorySize = unsafeBitCast(dlsym(asi, "ASI_PhysicalMemorySize"), to: MemorySize.self)

func str(_ s: Unmanaged<CFString>?) -> String { (s?.takeRetainedValue() as String?) ?? "nil" }

print("marketing name:", str(modelName(false)))   // false = friendly name
print("model identifier:", str(modelName(true)))  // true = hw.model style id
print("chip:", str(cpuKind()))
print("memory:", str(ramDescription()), "(\(memorySize()) bytes)")
