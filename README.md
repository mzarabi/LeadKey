<p align="center">
  <img src="LeadKey/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@1x.png" width="128" height="128" alt="LeadKey icon">
</p>

<h1 align="center">LeadKey</h1>

<p align="center">
  <strong>Your whole Mac, two keystrokes away.</strong><br>
  Hold a key, type a letter. LeadKey opens apps, sites, folders and scripts faster than you can reach for the mouse, and with search turned on it finds everything else as you type.
</p>

<p align="center">macOS 26+ · Swift &amp; SwiftUI · MIT</p>

---

## How it feels

```
hold ⌘   t                   →  Terminal
hold ⌘   o  m                →  Messages
hold ⌘   team      release   →  Microsoft Teams   (no key needed, with search turned on)
```

Prefer not to hold? Tap the leader on its own and type the same keys.

## Why LeadKey

**One key for everything.**
Use a modifier you barely touch, like right ⌘, right ⌥ or fn, as your leader. Pressed on its own it opens LeadKey. Combined with another key it does what it always did, so ⌘C and ⌘V keep working.

**Type to find anything.**
The launcher is opt-in: turn it on in Settings › Launcher. Then tap the leader twice and type a name, or in Hold mode just hold it and start typing. LeadKey fuzzy-searches your keys, every installed app and the pages of System Settings, so `team`, `mst` or `ms teams` all find Microsoft Teams. It learns which result you pick for what you type and ranks it higher next time. A result that has a key shows it, so you can type that next time. Type a sum such as `12*4`, or a number and a unit such as `72f` or `10km`, to read the answer (temperature, length, weight, volume and speed, all offline). Where Return is used, it copies the answer. Use ↑↓ to choose another result, then press Return, or let go in Hold mode, to open it.

**Press again to hide or cycle.**
If the app is already in front, its key hides it or brings its next window forward. One key launches the app, switches to it and puts it away again.

An app that only has windows on another Space is brought over with the normal macOS switch. Turn on Settings › General › Switch Spaces instantly to skip the slide. It needs Accessibility and uses private macOS features, so a macOS update can break it. With several displays, keep the pointer on the one you want to switch.

**Stays out of your way.**
A quick press shows no window at all: the app just opens. Keep holding and a Liquid Glass pill appears in the corner you choose. With the launcher on, holding a moment longer, or typing a couple of letters that aren't one of your keys, opens it with your most-picked apps or the matches so far, styled separately in Settings › Launcher. Let go and it's gone.

**Edit visually or in YAML.**
Build your keys on a map of your own keyboard: every assigned key lights up with its app icon, free keys are dashed, and a click on one assigns an app, link, folder, system action, shortcut or group. Drag a key onto another to make a group, or onto a group to move it in. Or edit `config.yaml` directly: it reloads the moment you save, and any problems are listed with the exact item at fault.

**Looks how you want.**
Pick where the key pill sits, and on which screen, in Settings. LeadKey can live in the menu bar, the Dock, both or neither (open it again from Finder to get back to Settings), and can launch at login.

**Native and private.**
Built in Swift and SwiftUI for macOS 26. LeadKey makes no network connections. It asks only for the one permission the trigger mode you choose needs, and takes nothing while a password field is focused.

## Get started

1. **Install** with Homebrew:
   ```sh
   brew install --cask mzarabi/tap/leadkey
   open -a LeadKey
   ```
   Needs macOS 26+ and [Homebrew](https://brew.sh). Update with `brew upgrade --cask`. If you built LeadKey from source before, delete `/Applications/LeadKey.app` first.

   LeadKey is signed with a self-signed certificate and is **not notarized by Apple**, so Apple has not checked it for malware. Installing clears the macOS quarantine flag so it can open. Install it only if you trust the source.
2. **Pick your leader** in Settings › Leader Key: a lone modifier tap or a hold.
3. **Grant the permission** it asks for. Tap needs Input Monitoring, Hold needs Accessibility.
4. **Try it.** Press the leader and then `?` to see every key. A starter config with Terminal, Finder, Safari and friends is ready on first launch.

## Two ways to trigger

| Mode | How it works | Best for | Permission |
| --- | --- | --- | --- |
| **Tap** (default) | Tap the leader on its own, then type the keys. Tap twice to open the launcher. | Long sequences, typing at your own pace | Input Monitoring |
| **Hold** | Hold the leader and type. A sequence runs as you press its last key. With search turned on, it runs when you let go instead, and anything else is a search. | Speed, and searching apps that have no key (with search on) | Accessibility |

## Make it yours

Edit keys in **Settings › Keys**, or by hand in `~/.config/leadkey/config.yaml`. The keyboard map follows your current keyboard layout; keys it doesn't show (space, function keys, other characters) appear under it as "Other keys". Double-click a group to look inside, and drag a key onto a breadcrumb above the map to move it up a level.

```yaml
- key: t
  app: Terminal                      # app name, bundle id or path

- key: o
  label: Open
  group:
    - { key: s, app: /Applications/Safari.app }
    - { key: m, app: com.apple.MobileSMS }

- key: w
  label: Web
  icon: globe                        # SF Symbol name, or a path to an image
  group:
    - { key: g, url: https://github.com, label: GitHub }
    - { key: r, url: "raycast://extensions/raycast/emoji-symbols/search-emoji-symbols" }

- key: d
  label: Folders
  group:
    - { key: d, folder: ~/Downloads }

- key: h
  shortcut: Morning routine      # runs a macOS Shortcut by name

- key: l
  system: lock                       # lock, sleep, display-sleep, screensaver, dark-mode, mute, volume-up, volume-down
```

- Each item has a single-character `key` (case-sensitive) and exactly one of `app`, `url`, `folder`, `system`, `shortcut` or `group`. `label` and `icon` are optional.
- Saving from Settings rewrites the file without comments. If it had comments, the old version is first kept as `config.yaml.bak`.
- The file's location can be changed in Settings › Keys (the "Config file" row).
- If the file has errors, saving from Settings first keeps it as `config.yaml.bak` (older backups are kept with a timestamp), so nothing is lost.
- The config can run apps, open URLs and run Shortcuts, so keep it writable only by you. LeadKey creates it with owner-only permissions.

## Keyboard reference

**While holding the leader**

| Key | Does |
| --- | --- |
| item keys | Run that item (with search on, it runs when you let go) |
| any other typing, then release | Open the highlighted search result (search on) |
| ↑ ↓ / Tab | Choose a different search result |
| ⌥ on the last key | Run the item in the background |
| ⌃ on a group key | Run everything in the group |
| ⌫ | Delete the last key |
| esc | Cancel |

**While the panel is open** (tap mode)

| Key | Does |
| --- | --- |
| item key | Run the action, or open the group |
| ⌥ + key | Run the action in the background and keep LeadKey open |
| ⌃ + group key | Run every action in the group |
| ⌫ | Go back one level |
| esc | Close |
| ⌘ , | Settings |

## Automate it

```sh
open leadkey://activate
open leadkey://hide
open leadkey://reload
open leadkey://settings
open "leadkey://navigate?keys=o,m"              # run o → m (needs the setting below)
open "leadkey://navigate?keys=o&execute=false"  # just open the "o" group
```

Any app or web page can open a `leadkey://` URL, so `navigate` can only open the panel and move through groups by default. To let it run actions too, turn on **Settings › General › Let leadkey:// URLs run actions**. Key lists longer than 32 are ignored.

## Privacy & permissions

macOS only lets an app see keys pressed in other apps if you allow it. LeadKey asks for the least each mode needs, and only when you choose that mode.

- **Tap: Input Monitoring.** A listen-only event tap watches for a lone tap of the modifier. It can't change or block keys, so LeadKey takes keyboard focus for the rest of the sequence. If you've also granted Accessibility, Tap mode uses the same key-taking tap as Hold mode instead: the app in front keeps keyboard focus, and clicking or switching apps closes the panel.
- **Hold: Accessibility.** While you hold the leader, the keys you type would go to the app in front, so LeadKey takes them with an active event tap. Only letters, digits and symbols are taken, and with search off a first key you haven't assigned is left alone unless the panel is already showing. Arrows, Return, F-keys and shortcuts with the other ⌘ pass through, and nothing is taken while a password field is focused. Cycling an app's windows also uses Accessibility.

Search history, settings and your config all stay on your Mac.

## Build from source

Requirements: macOS 26+, Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make test       # generate the project and run unit tests
make lint       # SwiftLint, strict (brew install swiftlint)
make run        # build and launch
make install    # Release build into /Applications, then launch it
make release    # publish a GitHub release and update the Homebrew cask
make generate   # just regenerate LeadKey.xcodeproj from project.yml
```

- `LeadKey.xcodeproj` is generated, so don't commit it. Edit `project.yml` instead.
- macOS ties Input Monitoring to the app's code signature, and ad-hoc signatures change on every build. To avoid granting access again after each build, sign with a stable certificate: create a gitignored `Local.mk` containing `SIGN_IDENTITY = <your certificate name>`.
- The app icon and the menu bar icon are generated by `swift scripts/make-icon.swift`. There's no Makefile target for it.

```
LeadKey/
  App/        entry point, AppModel (wiring), Preferences and its option types, URL scheme
  Trigger/    ModifierTapDetector and ModifierHoldSession (pure state machines), EventTapMonitor, TriggerManager
  Config/     YAML parser + validation, writer, key tree edits, ConfigStore, FileWatcher
  Panel/      NSPanel + SwiftUI views, key handling
  Search/     fuzzy matcher, search index, learned history
  Actions/    ActionRunner (apps, URLs, folders, shortcuts), system actions, app hide/cycle, notifications
  Settings/   Settings window: sidebar pages, keyboard map and key editor
LeadKeyTests/ Swift Testing tests for the parser, config editing and saving, file watching, triggers, search, app hide/cycle and the URL scheme
```

## License

[MIT](LICENSE) © 2026 Marcus Zarabi
