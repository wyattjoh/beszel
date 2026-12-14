# Beszel Glance

A macOS menu bar app and WidgetKit widget showing each machine's status, CPU, memory, disk, temperature and triggered alerts from a [Beszel](https://github.com/henrygd/beszel) hub.

The app polls the hub's PocketBase API as a normal user and writes a snapshot to its App Group; the widget only renders that snapshot, so it holds no credentials. The hub must allow password sign-in.

The Beszel logo (app and menu bar icons) comes from [henrygd/beszel](https://github.com/henrygd/beszel), MIT licensed. `Resources/AppIcon.svg` is the source for the app icon PNGs.

## Build

Requires Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen); `project.yml` is the source of truth and the `.xcodeproj` is generated.

Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and set your Apple Developer team ID and a bundle ID prefix you own. The App Group and bundle IDs derive from them.

- `just build`: Debug build into `.build/`.
- `just install`: Release build, copied to `~/Applications` and launched.

Then open Settings from the menu bar icon, enter the hub URL (for example `https://beszel.example.com`), email and password, and add the "Beszel" widget from the desktop or Notification Center.
