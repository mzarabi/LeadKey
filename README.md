# LeadKey

A keyboard launcher for macOS. Tap a leader key, then type a short sequence to open apps, URLs and folders, or run shell commands.

Inspired by [LeaderKey](https://github.com/mikker/LeaderKey) by Mikkel Malmberg. LeadKey is a from-scratch rewrite. It has a native macOS 26 look and can use a **lone modifier** (for example right ⌘) as the leader key.

## Development

Requirements: macOS 26+, Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make generate   # create LeadKey.xcodeproj from project.yml
make test       # run unit tests
make run        # build and launch
```

The `.xcodeproj` is generated, so don't commit it. Edit `project.yml` instead.
