# WakeOnLAN

A small macOS app (SwiftUI, macOS 13+) to:

- store a list of machines with MAC address and hostname/IP,
- send Wake-on-LAN magic packets to each one,
- show a green/red status indicator driven by a periodic ICMP ping.

> **Disclaimer:** This software is provided "as is", without warranty of any
> kind, express or implied. I give no guarantee that it works correctly, that
> it will wake your machines, or that it is fit for any particular purpose.
> You use it entirely at your own risk; the author is not liable for any
> damage, data loss or other consequences of using it. See [LICENSE](LICENSE).

## Download the app

A ready-built app is attached to each release on the
[Releases page](https://github.com/maciejurbanowicz/WakeOnLAN/releases) (`WakeOnLAN-<version>.zip`).

- **Requires:** macOS 13 Ventura or later.
- **Runs on:** Apple Silicon and Intel Macs (universal binary).

### Installing

1. Download the zip from the latest release and unzip it.
2. Move `WakeOnLAN.app` to your `Applications` folder.
3. Open it. The first launch needs one extra step (see below).

### "Apple could not verify…" / "cannot be opened"

The released app is **signed only locally (ad-hoc), not with an Apple
Developer ID, and it is not notarized by Apple**. macOS Gatekeeper therefore
blocks it the first time you open a downloaded copy. To allow it:

1. Try to open `WakeOnLAN.app` once and dismiss the warning.
2. Open **System Settings → Privacy & Security**, scroll down to the message
   about WakeOnLAN and click **Open Anyway**, then confirm.

On macOS 14 and earlier you can instead right-click (Control-click) the app,
choose **Open**, then **Open** again.

Alternatively, remove the download quarantine flag in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/WakeOnLAN.app
```

Only do this if you trust the download. If you'd rather not run a binary
someone else built, build it yourself from source (below); it's a small project.

## Build from source

1. Clone the repository:
   `git clone https://github.com/maciejurbanowicz/WakeOnLAN.git`
2. Double-click `WakeOnLAN.xcodeproj` to open it in Xcode.
3. Select the `WakeOnLAN` scheme, target "My Mac".
4. Press Cmd-R to build and run.

Minimum requirements: macOS 13.0 and Xcode 15+.

The app version is set in Xcode under Target `WakeOnLAN` → General → Identity
(`MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`); `Info.plist` reads it from
there.

## First run

- You may see a system prompt asking for local network access; allow it so that
  the Wake-on-LAN broadcast and ping can reach your LAN.
- The first time you click **Wake**, macOS may also prompt for network access.
- Data (your list of machines) is stored in `UserDefaults` under the key
  `machines.v1`.

## Status polling

Each machine is polled independently once per second (1 Hz). The ping timeout
is set to 900 ms so one slow host never blocks another. If you want a gentler
cadence, change `pollIntervalNanos` in `MachineStore.swift`.

Polling pauses while no app window is visible (hidden with ⌘H, minimised or
fully covered) and resumes, with an immediate ping, when the window shows again.
The app has a single main window; closing it quits the app.

## Editing and removing

- Each row has a pencil (edit) and trash (delete) button. Delete asks for
  confirmation first.
- The right-click context menu duplicates these actions.
- Swipe-to-delete also still works on the list row.

## Signing

The project uses **Automatic signing**. The first time you open it you may need
to set a Development Team under:

Project → Target `WakeOnLAN` → Signing & Capabilities → Team

If you don't have a paid Apple Developer account, Xcode will sign it locally
with your free Apple ID, which is fine for personal use.

The bundle identifier is `murb.space.WakeOnLAN` — change it under the same
tab if you plan to distribute the app.

## About the App Sandbox (important)

The ping implementation shells out to `/sbin/ping` through `Foundation.Process`.
`Process` is **not permitted inside the App Sandbox** on macOS. The included
entitlements file (`WakeOnLAN.entitlements`) therefore has:

```
com.apple.security.app-sandbox = false
com.apple.security.network.client = true
```

This is fine for running the app locally or distributing it outside the Mac App
Store (signed with Developer ID). If you want App Store distribution you will
need to switch to:

- a TCP-connect probe (e.g. try to connect to port 22/445/3389/5900), or
- Apple's `SimplePing` wrapper around ICMP,

and then re-enable `com.apple.security.app-sandbox = true`.

## Subnet-directed broadcast

The default broadcast address is `255.255.255.255`, which works on a flat LAN.
If your target machine sits on a different subnet that is reachable via an
IP helper / WOL relay, change the per-machine broadcast to the subnet-directed
broadcast address (e.g. `192.168.1.255`).

## File layout

```
WakeOnLAN/
├── LICENSE
├── README.md
├── WakeOnLAN.xcodeproj/
└── WakeOnLAN/
    ├── WakeOnLANApp.swift
    ├── Info.plist
    ├── WakeOnLAN.entitlements
    ├── Assets.xcassets/
    ├── Preview Content/
    ├── Models/
    │   └── Machine.swift
    ├── Services/
    │   ├── WakeOnLANService.swift
    │   ├── PingService.swift
    │   └── MachineStore.swift
    └── Views/
        ├── ContentView.swift
        ├── MachineRowView.swift
        └── MachineEditorView.swift
```

## License

Released under the [MIT License](LICENSE). Copyright (c) 2026 Maciej Urbanowicz.

As stated in the license and the disclaimer above, the software comes with
**no warranty or guarantee of any kind**.
