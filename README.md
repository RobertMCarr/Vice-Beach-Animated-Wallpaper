# Vice Beach Animated Wallpaper

Select **Vice Beach Animated Wallpaper** in **System Settings → Wallpaper** and **Screen Saver**. A single thumbnail is enough. Press **⌘ Space**, open **Vice Beach Animated Wallpaper**, then choose **Palma Motel**, **Marina** or **Random on Play**. [Production plan, native playback and rebuild guide](LOCATIONS.md) · [Palma preview](Renders/Palma.mp4) · [Marina preview](Renders/Marina.mp4)

## Original macOS template notes

Write one shader. Get three things from it:

- **A wallpaper for macOS 26 and later** that animates on the lock screen and during the screen saver. Unlocking freezes the last frame on the desktop. It appears in System Settings > Wallpaper, in both the wallpaper and the screen saver lists.
- **A classic screen saver** (`.saver`) for macOS 12 and later. It only animates.
- **A browser preview** with live reload, for working on the scene on any computer.

The engine is Neon Causeway's, which runs on macOS 27.2.1, with everything specific to that scene moved into `scene.conf`. Only the shader and `scene.conf` change from one scene to the next.

## Make a new one

    ./new-scene.sh "Harbour Lights"        # creates ../harbour-lights
    cd ../harbour-lights
    ./preview.sh                           # opens the browser preview

1. Edit `Scene/Scene.glsl`. Each time you save, the preview reloads. Compile errors appear on screen with their line numbers, and the last working version keeps running.
2. Set the loop length, tile moment, easing and preview jump points in `scene.conf`.
3. On the Mac, run `./build.sh`. It draws `build/test-frame.png` with Metal, which catches anything WebGL accepted and Metal does not. On macOS 26 or later it also builds the wallpaper and runs its tests.
4. Run `./install.sh`, then choose the scene in System Settings > Wallpaper. Choose it again under **Screen Saver…**. Start the screen saver to watch it move.

When the template gets a fix, run `./update-scene.sh <scene folder>` from the template to copy its engine into a scene you made earlier. It leaves `Scene/` and `scene.conf` alone.

To bring a finished scene such as Neon Causeway across, copy its `Scene.glsl` over `Scene/Scene.glsl`, then set `LOOP_SECONDS=3600` and its names in `scene.conf`. Its `render()` signature is the same.

## What is where

| Path | What it is | Edit it? |
|---|---|---|
| `Scene/Scene.glsl` | The whole animation: a pure function of pixel and time | Yes, every scene |
| `scene.conf` | Name, IDs, loop length, tile moment, easing, desktop behaviour | Yes, every scene |
| `preview.sh` | Live browser preview | |
| `build.sh` | Builds into `build/`. Installs nothing | |
| `install.sh` / `uninstall.sh` | Install or remove for the current user. No password needed | |
| `Engine/Wallpaper/` | The wallpaper extension (Swift) and its self-test | Rarely |
| `Engine/Common/SCRenderer.*` | Metal renderer shared by everything on the Mac | Rarely |
| `Engine/Saver/` | The classic screen saver | Rarely |
| `Engine/Shaders/` | The lines that turn `Scene.glsl` into Metal | Rarely |
| `Engine/Preview/template.html` | The preview page | Rarely |
| `LEARNINGS.md` | What it took to make the wallpaper extension work, and how to debug it | Read when something breaks |

`build/` holds generated files only, and `.gitignore` leaves it out.

## Writing a scene

`Scene.glsl` must define:

```glsl
vec3 render(vec2 frag, vec2 res, float t, float n)
```

- `frag` is the pixel position, with the origin at the bottom left. `res` is the size in pixels.
- `t` is scene time in seconds, from 0 to `LOOP_SECONDS`.
- `n` is the number of samples per pixel along each axis. Moving frames use 1; held frames and stills use 3. Keep the starter's `render()`, which handles this, and write your scene in `scene()`.

**The picture must depend on nothing but its arguments.** There is no state between frames. That is what lets every display show the same moment, lets the clock ease to a stop anywhere, and lets the scene resume after a restart.

**The loop must be seamless.** Time wraps from `LOOP_SECONDS` back to 0, so anything that repeats must repeat a whole number of times per loop:

- `cycle(t, n)` gives 0..1 for something that happens `n` times per loop. `wave(t, n)` is a sine with `n` periods per loop. Keep `n` a whole number.
- Scroll noise by whole periods per loop. `fbm` repeats every 64 units along x, so `p.x + t * 64.0 / LOOP_SECONDS` scrolls once per loop.
- Press **Check loop seam** in the preview to play the last 4 seconds into the wrap.

**The same file is compiled as WebGL and as Metal.** Stay inside what both accept:

- Use `#define` for constants. There are no global variables, not even `const` ones.
- Write floats with a decimal point: `1.0`, not `1`. GLSL does not convert integers.
- Use `ATAN2(y, x)`, not two-argument `atan`. `mod` works: the Metal prelude defines it.
- Give `min`, `max`, `clamp` and `step` arguments of one type. Write `max(c, vec3(0.0))`, not `max(c, 0.0)`. A scalar is fine as the last argument of `mix`.
- No `out` or `inout` parameters, matrices, arrays, textures, `dFdx` or `fwidth`. For antialiasing, use the `px` value (one pixel) with `fill(distance, px)`.
- Avoid names that are reserved in either language: `half`, `sample`, `kernel`, `vertex`, `fragment`, `constant`, `device`, `thread`, `texture`, `input`, `output`, `filter`.
- Use the starter's `h1` and `h2` hashes. Hashes built from `sin` give different results on different GPUs.

**Keep it fast enough.** A moving frame should take under about 20 ms at 2560 pixels wide on the Mac's GPU. The wallpaper and the saver lower the resolution when frames run slow. The preview shows the size it is drawing at. A held frame can take much longer, because it is drawn once.

## scene.conf

| Setting | Meaning |
|---|---|
| `NAME` | Shown in System Settings. No `" \ < > & /` |
| `SLUG` | Letters and digits. Names the files, processes and Objective-C classes, so it must differ between scenes |
| `ID` | Reverse-DNS prefix, unique to the scene: `local.harbourlights` |
| `KEY` | Optional. The ID System Settings remembers your choice by. Defaults to `SLUG` in lowercase. Only set it to keep an existing scene selected after moving it onto the template |
| `DESCRIPTION` | One sentence for the Settings entry |
| `LOOP_SECONDS` | How long before the scene repeats |
| `START_TIME` | Where the clock starts the first time. Later it resumes from the moment it was holding |
| `TILE_TIME` | The moment on the Settings tile and in `build/test-frame.png` |
| `EASE_IN` / `EASE_OUT` | Seconds to reach full speed when the screen locks, and to stop when you unlock |
| `DESKTOP` | `lock` animates on lock and during the saver, freezing immediately on unlock. `saver` animates only during the screen saver and freezes immediately on wake. `hold` freezes on the desktop, like the Macintosh wallpaper. `move` keeps moving, which costs battery |
| `PHASES` | Jump buttons in the preview: `"Dawn@0,Noon@135"` |

Restart `./preview.sh` after changing `scene.conf`.

## On the Mac

- **First build:** `./build.sh`. It needs Apple's Command Line Tools (`xcode-select --install`), not Xcode.
- **Shader errors:** Metal errors give `Scene.glsl` line numbers.
- **Outputs:** `build/test-frame.png` is drawn by Metal, and `build/held-frame.png` is the frame the wallpaper holds. Compare them with the preview.
- **What it is doing:** `/usr/bin/log show --last 10m --predicate 'subsystem == "<ID>.wallpaper"'`. Type `/usr/bin/log` in full, because zsh has its own `log` command.
- **After changing a scene:** run `./install.sh` again. The Settings tile is redrawn for each build.
- **Remove:** choose a different wallpaper and screen saver first, then run `./uninstall.sh`.

## Caveats

- The wallpaper uses Apple's private WallpaperExtensionKit, so a macOS update can break it. The build's test fails with "answers every method macOS requires" if the protocol changes. `LEARNINGS.md` explains where to start.
- Use the wallpaper or the classic saver, not both. On macOS 26 and later, `install.sh` installs the wallpaper.
- The old Neon Causeway screen saver installed a helper that sets a still wallpaper whenever that saver stops. If it is still installed, it will replace these wallpapers. Run Neon Causeway's own `uninstall.sh` to remove it.
- [Phosphene](https://github.com/kageroumado/phosphene) and [MagicWall](https://github.com/davidullo/magicwall), both MIT licensed, showed how the wallpaper extension point works.
