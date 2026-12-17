// Turn emoji into their names with CoreEmoji, the engine behind emoji search.
// Run: swift main.swift
import Foundation

let ce = dlopen("/System/Library/PrivateFrameworks/CoreEmoji.framework/CoreEmoji", RTLD_NOW)

typealias LocaleData = @convention(c) (CFString) -> OpaquePointer?
typealias TokenCreate = @convention(c) (CFString, OpaquePointer?) -> OpaquePointer?
typealias IsSingleEmoji = @convention(c) (CFString) -> Bool
typealias CopyName = @convention(c) (OpaquePointer, OpaquePointer?) -> Unmanaged<CFString>?
typealias ContainsEmoji = @convention(c) (CFString) -> Bool

let localeData = unsafeBitCast(dlsym(ce, "CEMCreateEmojiLocaleData"), to: LocaleData.self)
let tokenCreate = unsafeBitCast(dlsym(ce, "CEMEmojiTokenCreateWithString"), to: TokenCreate.self)
let isSingleEmoji = unsafeBitCast(dlsym(ce, "CEMStringIsSingleEmoji"), to: IsSingleEmoji.self)
let copyName = unsafeBitCast(dlsym(ce, "CEMEmojiTokenCopyName"), to: CopyName.self)
let contains = unsafeBitCast(dlsym(ce, "CEMStringContainsEmoji"), to: ContainsEmoji.self)

let english = localeData("en" as CFString)
let text = "Ship it 🚀 then celebrate 🎉🍕"
print("contains emoji:", contains(text as CFString))
for character in text where isSingleEmoji(String(character) as CFString) {
  guard let token = tokenCreate(String(character) as CFString, english) else { continue }
  let name = copyName(token, nil)?.takeRetainedValue() as String?
  print(" \(character)  \(name ?? "?")")
}
