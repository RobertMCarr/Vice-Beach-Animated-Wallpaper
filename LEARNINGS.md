# What it took, and how to debug it

Notes from building Neon Causeway on macOS 27.2.1 (December 2026). Read this when a build or install misbehaves, or when macOS changes.

## Status of this template

- The engine code comes from the Neon Causeway wallpaper that macOS loaded and showed in System Settings on macOS 27.2.1. Its 18 self-tests passed there.
- The template builds on macOS 27.2.1 (18 December 2026), and all 19 of its self-tests passed, including the starter scene compiled by Metal. The fix for the desktop that moved during System Settings' preview (`Presence.swift`, the two kinds of motion in `Stage.swift`) has not been built on a Mac yet. The template has not been installed yet: whether macOS lists the starter scene in System Settings is still unchecked.
- Scripts run under macOS's `/bin/bash`, which is version 3.2. Declare arrays first, then assign them: `local name=(...)` lost the file list there.
- Never confirmed, even for Neon Causeway: the scene moving on the real lock screen, then easing to a stop after unlocking. The code and tests say it does, but nobody has watched it happen.
- Unknown: whether macOS goes straight from `idle` (screen saver) to `default` (desktop) when a password is required.

## Why a wallpaper extension and not a screen saver

- A classic screen saver runs sandboxed inside `legacyScreenSaver` and cannot change the wallpaper. Neon Causeway's first version worked around that with a helper that ran all the time and set a still picture whenever the saver stopped. It worked, but needed a permanent background process.
- macOS 26 added wallpaper extensions. Apple's Macintosh wallpaper is one: `/System/Library/ExtensionKit/Extensions/WallpaperMacintoshExtension.appex`. One process provides the lock screen, the screen saver and the desktop, and is told which it is showing. That gives the mechanism the helper could only imitate.

## The extension point

- The extension point is `com.apple.wallpaper` (ExtensionKit), and the private framework is `/System/Library/PrivateFrameworks/WallpaperExtensionKit.framework`. No SDK headers exist.
- **No private entitlement and no certificate are needed.** An ad hoc signed, sandboxed extension loads. Entitlements: `com.apple.security.app-sandbox` only. SIP stays on.
- The bundle layout is `<Name>.app/Contents/Extensions/<Exec>.appex`. In the extension's Info.plist, `CFBundlePackageType` is `XPC!`, and `EXAppExtensionAttributes > EXExtensionPointIdentifier` is `com.apple.wallpaper`.
- **Link with `-Xlinker -e -Xlinker _NSExtensionMain`.** Without it the process launches but never takes WallpaperAgent's connection. Xcode adds this for extensions; a hand-made build has to add it.
- The extension uses the system's own protocol objects, found by mangled name: `_TtP21WallpaperExtensionKit29WallpaperExtensionXPCProtocol_` (calls in) and `_TtP21WallpaperExtensionKit34WallpaperExtensionProxyXPCProtocol_` (calls back). Argument and reply types then always match the running macOS. The test lists any required method that `Handler` does not answer.
- **Do not use `NSXPCConnection.setCodeSigningRequirement`.** It crashes on connections that ExtensionKit hands over. `Connection.swift` checks the caller's audit token against `anchor apple` instead.

## The protocol, as used here

- `presentationMode`: `idle` is the screen saver, `locked` the lock screen, `default` the desktop. `activityState` contains `suspended` when the wallpaper is hidden.
- `acquire` asks for a surface and gets a `CAContext` ID. The extension creates a private `CAContext.remoteContext(options: ["displayId": ...])`, sets a `CAMetalLayer` as its layer, and replies with a `WallpaperRemoteContextXPC` whose ivar `box` holds the context ID. **Draw a frame before replying, or the screen flashes black.**
- `snapshot` must return a `WallpaperSnapshotXPC` whose ivar `rawValue` holds a retained `IOSurface`. **Without snapshots, transitions show grey.** When the held frame changes, call `invalidateSnapshots` on the host.
- Reply objects are made by writing their single ivar directly (`HostTypes.swift`), with a size check so a changed layout fails safely.
- Requests are private Swift types. `HostTypes.swift` reads the fields it needs (`destination.size`, `scaleFactor`, `directDisplayID`, `presentationMode`, `activityState`) by reflection.
- A display that sleeps asks for the same surface again, so surfaces are kept for 15 seconds after `invalidate`.
- **Don't decide motion from surface modes alone.** Neon Causeway kept animating on the desktop while System Settings' screen saver dialog was open. Its log showed why: the dialog's preview uses a full-size surface marked `idle`, which looks exactly like the real screen saver, and one shared clock drives every surface. Now `Presence.swift` only believes macOS itself: `CGSessionCopyCurrentDictionary()["CGSSessionScreenIsLocked"]` and the distributed notifications `com.apple.screenIsLocked`/`screenIsUnlocked` and `com.apple.screensaver.didstart`/`didstop`. Motion macOS confirms moves every surface and sets the desktop's new moment. Unconfirmed motion (a preview, or a lock-screen surface left open) moves only its own surface, for at most a minute, and the scene then returns to the desktop's moment. The `Moving (confirmed…)`/`(unconfirmed…)` log lines show which happened.
- Still unknown: whether the macOS 26 wallpaper screen saver posts `com.apple.screensaver.didstart`, and whether a sandboxed extension receives these notifications. Look for `Heard` lines in the log after a real screen saver and a lock. Without them, the screen saver still animates, but as unconfirmed motion: the desktop goes back to its moment afterwards instead of easing to a new one. Locking is unaffected, because the session lock state is read directly.
- Settings entries are a `WallpaperSettingsViewModelsXPC`. `Settings.swift` archives its own `Encodable` structs and decodes them as that class. Supply both the `desktop` and `screenSaver` models to appear in both lists. The tile is a PNG in the extension's container.

## Installing

- `lsregister -f` alone skips an embedded extension. Use `lsregister -f -R <app>`, or `pluginkit -a <appex>`.
- Register only one copy. Unregister the build folder's copy (`lsregister -u`) before installing.
- Open the app once. macOS only uses an app's extensions after the app has been opened.
- `killall <Exec> WallpaperAgent` makes macOS forget the previous copy's path. Both restart by themselves.
- If the pane does not update, open the Appearance pane, then the Wallpaper pane, to make it ask again.

## Debugging

- **Logs:** use `/usr/bin/log`. In zsh, plain `log` is a built-in command that prints nothing useful, which looks like an empty log.

      /usr/bin/log show --last 10m --info --predicate 'subsystem == "<ID>.wallpaper"'
      /usr/bin/log show --last 10m --info --predicate 'process == "WallpaperAgent" AND eventMessage CONTAINS "<id>"'

- **Registered?** `pluginkit -mAvv -p com.apple.wallpaper | grep -A2 <id>`
- **Launched?** `pgrep -lf <Exec>.appex`. Use `pgrep -f` and `pkill -f` with this name: `killall` may miss process names longer than 16 characters. The sandbox folder `~/Library/Containers/<ID>.wallpaper.extension` appears the first time it runs.
- **Crashed?** `~/Library/Logs/DiagnosticReports/<Exec>-*.ips`
- **Protocol changed after a macOS update?** Run `./build.sh wallpaper` and read the test. To see what the system now expects, print the protocol's methods with `protocol_copyMethodDescriptionList` and the reply classes' ivars with `class_copyIvarList`, after `dlopen` of the framework. Phosphene's `REFERENCE.md` describes an earlier version.

## The classic screen saver

- Every classic saver runs in one shared `legacyScreenSaver` process. Two bundles with the same Objective-C class name collide, and macOS may load the wrong one. `build.sh` renames the classes after `SLUG`.
- After reinstalling, `killall legacyScreenSaver`, or System Settings keeps showing the old version.
- `isPreview` is unreliable on recent systems, and `stopAnimation` is not always called.

## The shader

- One file is compiled as WebGL in the browser and as Metal on the Mac, at run time with `newLibraryWithSource`. No Metal compiler is needed to build, and the browser preview matches the Mac closely: Neon Causeway's WebGL frames matched a C++ build of the same file within 0.5%.
- Large frames are drawn in 128-row strips, each its own command buffer, so a slow GPU never trips the system's per-job time limit.
- Moving frames step their resolution up or down every 45 frames by measured GPU time: slower than 22 ms steps down, faster than 7 ms steps up.
