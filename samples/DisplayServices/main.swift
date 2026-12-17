// Read the built-in display's brightness with DisplayServices.
// Run: swift main.swift
import Foundation
import CoreGraphics

let ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)

typealias CanChange = @convention(c) (CGDirectDisplayID) -> Bool
typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32

let canChange = unsafeBitCast(dlsym(ds, "DisplayServicesCanChangeBrightness"), to: CanChange.self)
let getBrightness = unsafeBitCast(dlsym(ds, "DisplayServicesGetBrightness"), to: GetBrightness.self)

let display = CGMainDisplayID()
var level: Float = 0
let err = getBrightness(display, &level)
print("can change brightness: \(canChange(display))")
print("brightness: \(String(format: "%.2f", level)) (error \(err))")
