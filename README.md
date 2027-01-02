<p align="center">
  <img src="LeadKey/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@1x.png" width="128" height="128" alt="LeadKey icon">
</p>

<h1 align="center">LeadKey</h1>

<p align="center">
  <strong>Your whole Mac, two keystrokes away.</strong><br>
  Hold a key, type a letter. Open apps, sites, folders and scripts without the mouse.
</p>

<p align="center">macOS 26+ · Swift &amp; SwiftUI · MIT</p>

---

## How it feels

```
hold ⌘   t                   →  Terminal
hold ⌘   o  m                →  Messages
hold ⌘   team      release   →  Microsoft Teams   (search on)
```

Prefer not to hold? Tap the leader on its own and type the same keys.

## Features

- **One leader key.** Pick a key you barely use, like right ⌘, right ⌥ or fn. On its own it opens LeadKey. With another key it does what it always did, so ⌘C and ⌘V keep working.
- **Search anything.** Turn on the launcher and fuzzy-search your keys, apps and System Settings pages. `mst` finds Microsoft Teams, and LeadKey learns what you pick.
- **Quick answers.** Type `12*4`, `72f` or `10km` to get the result, offline.
- **Press again to hide.** If the app is already in front, its key hides it or cycles its windows.
- **Out of the way.** A quick press shows nothing. Hold and a small glass pill appears in the corner you choose.
- **Edit visually or in YAML.** Build keys on a map of your own keyboard, or edit `config.yaml`. It reloads when you save.
- **Private.** No network connections. It asks only for the one permission your trigger mode needs, and takes nothing while a password field is focused.

## Install

```sh
brew install --cask mzarabi/tap/leadkey
open -a LeadKey
```

Needs macOS 26+ and [Homebrew](https://brew.sh). Update with `brew upgrade --cask`. Signed with a Developer ID certificate and notarized by Apple. If you built LeadKey from source before, delete `/Applications/LeadKey.app` first.

Then:

1. Pick your leader in **Settings › Leader Key**: a lone tap or a hold.
2. Grant the permission it asks for (Tap: Input Monitoring, Hold: Accessibility).
3. Press the leader, then `?` to see every key. A starter config is ready on first launch.

## Tap or hold

| | Tap (default) | Hold |
| --- | --- | --- |
| **How** | Tap the leader, then type keys | Hold the leader and type |
| **Best for** | Long sequences, your own pace | Speed |
| **Permission** | Input Monitoring | Accessibility |

## Your keys

Edit in **Settings › Keys**, or by hand in `~/.config/leadkey/config.yaml`:

```yaml
- key: t
  app: Terminal                      # app name, bundle id or path

- key: o
  label: Open
  group:
    - { key: s, app: /Applications/Safari.app }
    - { key: m, app: com.apple.MobileSMS }

- key: g
  url: https://github.com

- key: l
  system: lock
```

Each item has a single-character `key` and exactly one of `app`, `url`, `folder`, `system`, `shortcut` or `group`. `label` and `icon` are optional.

<details>
<summary><strong>Config details</strong></summary>

<br>

More examples:

```yaml
- key: w
  label: Web
  icon: globe                        # SF Symbol name, or a path to an image
  group:
    - { key: g, url: https://github.com, label: GitHub }

- key: d
  folder: ~/Downloads

- key: h
  shortcut: Morning routine          # runs a macOS Shortcut by name
```

- `system` takes `lock`, `sleep`, `display-sleep`, `screensaver`, `dark-mode`, `mute`, `volume-up` or `volume-down`.
- `key` is case-sensitive.
- Saving from Settings rewrites the file without comments. The old version is kept as `config.yaml.bak` first, and older backups get a timestamp.
- The file's location can be changed in Settings › Keys.
- The config can run apps, open URLs and run Shortcuts, so keep it writable only by you. LeadKey creates it with owner-only permissions.

</details>

<details>
<summary><strong>Search and the launcher</strong></summary>

<br>

Turn it on in **Settings › Launcher**. Tap the leader twice and type, or in Hold mode hold it and start typing. Use ↑↓ to choose a result, then Return (or let go in Hold mode) to open it. Where Return is used on an answer, it copies it.

Unit conversions cover temperature, length, weight, volume and speed.

</details>

<details>
<summary><strong>Keyboard reference</strong></summary>

<br>

**While holding the leader**

| Key | Does |
| --- | --- |
| item keys | Run that item (with search on, it runs when you let go) |
| other typing, then release | Open the highlighted search result |
| ↑ ↓ / Tab | Choose a different search result |
| ⌥ on the last key | Run in the background |
| ⌃ on a group key | Run everything in the group |
| ⌫ | Delete the last key |
| esc | Cancel |

**While the panel is open** (tap mode)

| Key | Does |
| --- | --- |
| item key | Run the action, or open the group |
| ⌥ + key | Run in the background and keep LeadKey open |
| ⌃ + group key | Run every action in the group |
| ⌫ | Go back one level |
| esc | Close |
| ⌘ , | Settings |

</details>

<details>
<summary><strong>Automate it (leadkey:// URLs)</strong></summary>

<br>

```sh
open leadkey://activate
open leadkey://hide
open leadkey://reload
open leadkey://settings
open "leadkey://navigate?keys=o,m"              # run o → m
open "leadkey://navigate?keys=o&execute=false"  # just open the "o" group
```

Any app or web page can open a `leadkey://` URL, so `navigate` can only open the panel and move through groups by default. To let it run actions too, turn on **Settings › General › Let leadkey:// URLs run actions**. Key lists longer than 32 are ignored.

</details>

<details>
<summary><strong>Privacy and permissions</strong></summary>

<br>

macOS only lets an app see keys pressed in other apps if you allow it. LeadKey asks for the least each mode needs.

- **Tap: Input Monitoring.** A listen-only event tap watches for a lone tap of the modifier. It can't change or block keys, so LeadKey takes keyboard focus for the rest of the sequence. If you've also granted Accessibility, Tap mode uses the same key-taking tap as Hold mode: the app in front keeps focus, and clicking or switching apps closes the panel.
- **Hold: Accessibility.** While you hold the leader, LeadKey takes the keys you type with an active event tap. Only letters, digits and symbols are taken. With search off, a first key you haven't assigned is left alone unless the panel is already showing. Arrows, Return, F-keys and shortcuts with the other ⌘ pass through, and nothing is taken while a password field is focused. Cycling an app's windows also uses Accessibility.

Search history, settings and your config all stay on your Mac.

</details>

<details>
<summary><strong>Spaces, displays and the menu bar</strong></summary>

<br>

- An app that only has windows on another Space is brought over with the normal macOS switch. Turn on **Settings › General › Switch Spaces instantly** to skip the slide. It needs Accessibility and uses private macOS features, so a macOS update can break it. With several displays, keep the pointer on the one you want to switch.
- Pick where the key pill sits, and on which screen, in Settings.
- LeadKey can live in the menu bar, the Dock, both or neither (open it again from Finder to get back to Settings), and can launch at login.

</details>

## Build from source

Requirements: macOS 26+, Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make test       # generate the project and run unit tests
make lint       # SwiftLint, strict (brew install swiftlint)
make run        # build and launch
make generate   # just regenerate LeadKey.xcodeproj from project.yml
```

`LeadKey.xcodeproj` is generated, so don't commit it. Edit `project.yml` instead. macOS ties Input Monitoring to the code signature, and ad-hoc signatures change on every build. To avoid granting access again each time, create a gitignored `Local.mk` with `SIGN_IDENTITY = <your certificate name>`.

<details>
<summary><strong>Project layout</strong></summary>

<br>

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

</details>

## License

[MIT](LICENSE) © 2026 Marcus Zarabi
