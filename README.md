<p align="center">
  <img src="LeadKey/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@1x.png" width="128" height="128" alt="LeadKey icon">
</p>

<h1 align="center">LeadKey</h1>

<p align="center">
  <strong>Your whole Mac, two keystrokes away.</strong><br>
  Tap a key, type a letter. Open apps, sites, folders and scripts without the mouse.
</p>

<p align="center">macOS 26+ · Swift &amp; SwiftUI · MIT<br>Signed and notarized by Apple</p>

---

## How it feels

```
tap ⌘   t                    →  Terminal
tap ⌘   o  m                 →  Messages
tap ⌘ ⌘ team      return     →  Microsoft Teams   (search on)
```

## Features

- **One leader key.** Pick a key you barely use, like right ⌘, right ⌥ or fn. On its own it opens LeadKey. With another key it does what it always did, so ⌘C and ⌘V keep working.
- **Search anything.** Turn on search and fuzzy-search your keys, apps and System Settings pages. `mt` finds Microsoft Teams, and LeadKey learns what you pick.
- **Quick answers.** Type `12*4`, `72f` or `10km` to get the result, offline.
- **Press again to hide.** If the app is already in front, its key hides it or cycles its windows.
- **Out of the way.** A small glass pill appears in the corner you choose, and goes away when you are done.
- **Edit visually or in YAML.** Build keys on a map of your own keyboard, or edit `config.yaml`. It reloads when you save.
- **Private.** No network connections. It asks only for Input Monitoring, and takes nothing while a password field is focused.

## Install

```sh
brew install --cask mzarabi/tap/leadkey
```

## Getting started

1. Grant Input Monitoring when asked, so LeadKey can notice a tap of the leader. Accessibility is optional: with it, the app in front keeps focus while you type.
2. Tap the leader, then `?` to see every key. A starter config is ready on first launch.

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
<summary><strong>Search</strong></summary>

<br>

Turn it on in **Settings › Search**. Tap the leader twice and type. Use ↑↓ to choose a result, then Return to open it. Where Return is used on an answer, it copies it.

Settings › Search › Matching sets how strict matching is. **Balanced** (default) wants each run of letters to start a word, so `mt` finds Microsoft Teams. **Loose** lets letters sit anywhere in order, and also matches through group names. **Strict** wants what you typed to appear in the name as typed.

Unit conversions cover temperature, length, weight, volume and speed.

</details>

<details>
<summary><strong>Keyboard reference</strong></summary>

<br>

**While the panel is open**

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

macOS only lets an app see keys pressed in other apps if you allow it. LeadKey asks for the least it needs.

- **Input Monitoring.** A listen-only event tap watches for a lone tap of the modifier. It can't change or block keys, so LeadKey takes keyboard focus for the rest of the sequence.
- **Accessibility (optional).** With it, the tap takes the keys you type while the panel is open, so the app in front keeps focus. Only letters, digits and symbols are taken, clicking or switching apps closes the panel, and nothing is taken while a password field is focused. Cycling an app's windows also uses Accessibility.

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
  Trigger/    ModifierTapDetector (pure state machine), EventTapMonitor, TriggerManager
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
