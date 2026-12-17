---
title: Look up users and groups by name, ID or UUID
framework: DarwinDirectoryQuery
blurb: An Objective-C query layer over the system's user and group records. It returns the built-in accounts and groups, but not the person logged in.
area: system-services
tested: 27.2.1
status: works
sample: DarwinDirectoryQuery/main.m
sideEffects: None.
---

`getpwnam` and `getgrgid` have been the way to look up accounts for decades. DarwinDirectoryQuery wraps the same data in objects: `DDQUser` and `DDQGroup`, with lookups by name, numeric ID and UUID, and `allUsers` and `allGroups` to list everything. (`DarwinDirectory` is the sibling framework with `DDUser` and `DDGroup`, which have setters. That one wasn't tested.)

## How it works

1. `dlopen` DarwinDirectoryQuery.
2. Use class methods on `DDQUser`: `userWithName:`, `userWithUID:`, `userWithUUID:`, `allUsers`. Use `DDQGroup`: `groupWithName:`, `groupWithGID:`, `groupWithUUID:`, `allGroups`. A lookup that finds nothing returns `nil`.
3. Read properties: `name`, `uid`, `primaryGroupID`, `fullName`, `homeDirectory`, `shell`, `uuid` for users; `name`, `gid`, `members`, `uuid` for groups. `members` is a set of `DDQUser` objects.

## What the test showed

- `root` came back with uid 0, group 0, the full name "System Administrator", home `/var/root` and shell `/bin/sh`.
- `userWithUID:0` returned `root`, and `groupWithGID:0` returned `wheel`.
- Every record returned by `allUsers` and `allGroups` agreed with `getpwuid` and `getgrgid` on name (and for users, home and shell). That was 0 mismatches over about 130 users and 160 groups.
- **The account running the process wasn't in the results.** `userWithUID:` with the current uid returned `nil`, and `allUsers` had no uid between 500 and 999. `dscl . -list /Users` listed one more user than `allUsers` did. So treat this as the system-account directory, not the full local directory. Use `getpwuid` or `dscl` to find login users.

## Calls worth knowing

| Call | What it does |
| --- | --- |
| `DDQUser` `+userWithName:`, `+userWithUID:`, `+userWithUUID:` | Look up one user |
| `DDQUser` `+allUsers` | Every user it knows about |
| `DDQUser` `name`, `uid`, `primaryGroupID`, `homeDirectory`, `shell`, `fullName`, `uuid` | Record fields |
| `DDQGroup` `+groupWithName:`, `+groupWithGID:`, `+groupWithUUID:`, `+allGroups` | Group lookups |
| `DDQGroup` `members` | The users in a group |
| `DDQUser` `+mutableUsers`, `DDQGroup` `+mutableGroups` | Present, but described from their names only. They returned 0 users and a few groups here and the sample doesn't use them |

## Example output

```
root: uid 0, group 0, full name "System Administrator", home /var/root, shell /bin/sh
root uuid: FFFFEEEE-DDDD-CCCC-BBBB-AAAA00000000
userWithUID:0 -> root
admin: gid 80, <n> member(s)
groupWithGID:0 -> wheel
unknown name -> nil
allUsers: <n> records, 0 disagree with getpwuid
allGroups: <n> records, 0 disagree with getgrgid
current account (uid >= 500) found by userWithUID: no
allUsers records with uid 500-999: 0
```

## Caveats

- The `uuid` of `root` is the well-known fixed value shown above, not something machine-specific.
- Selectors are private and found by type encoding. Their behaviour on a Mac bound to a directory server (Active Directory, OpenDirectory) wasn't tested.
- Read-only. Nothing here creates or edits accounts.
