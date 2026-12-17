// Evaluate a math expression with the same engine Spotlight uses.
// Run: swift main.swift
import Foundation

let calc = dlopen("/System/Library/PrivateFrameworks/Calculate.framework/Calculate", RTLD_NOW)

// int CalculatePerformExpression(char *expr, int significantDigits, int flags, char *answer)
typealias Perform = @convention(c) (UnsafePointer<CChar>, Int32, Int32, UnsafeMutablePointer<CChar>) -> Int32
let perform = unsafeBitCast(dlsym(calc, "CalculatePerformExpression"), to: Perform.self)

for expr in ["2+2", "sqrt(2)*10", "2^64", "sin(pi/2)", "(1+2)*3/4"] {
  var answer = [CChar](repeating: 0, count: 256)
  let ok = perform(expr, 10, 1, &answer)
  print("\(expr) = \(String(cString: answer)) (ok \(ok))")
}
