# Vice Beach Animated Wallpaper

Two miniature waterfront scenes for macOS. Watch traffic pass the pool at **Palma Motel** or boats cut through the reflections at **Marina**. Each scene runs through a 30-minute day and night cycle, with changing weather, traffic and boat activity.

On macOS 26 or later, Vice Beach animates on the lock screen and during the screen saver. **When you unlock your Mac, the last frame settles into a still desktop wallpaper.**

## Previews

| Palma Motel | Marina |
| :---: | :---: |
| [![Palma Motel in daylight with the courtyard pool and yellow coupe](Renders/Palma-day.png)](Renders/Palma-day.png) | [![Marina in daylight with the waterfront service station and docks](Renders/Marina-day.png)](Renders/Marina-day.png) |
| [![Palma Motel at night with neon lights around the pool](Renders/Palma-night.png)](Renders/Palma-night.png) | [![Marina at night with lights reflected in the water](Renders/Marina-night.png)](Renders/Marina-night.png) |
| [Palma Motel video · 24 seconds](Renders/Palma.mp4) | [Marina video · 24 seconds](Renders/Marina.mp4) |

Click a still for the full-size render. The videos compress the entire lighting cycle into 24 seconds. If GitHub shows a file page, click **Download raw file** and open the MP4 in QuickTime Player.

## Install

Use a Mac with Metal support and Apple's Command Line Tools. The scene assets are included. You can install without Blender, full Xcode or Git LFS.

| macOS | What `./install.sh` installs |
| --- | --- |
| 26 or later | Wallpaper, lock screen and screen saver with a location picker app |
| 12 through 15 | Classic screen saver only |

1. Open **Terminal**. If you haven't installed Apple's Command Line Tools, run the following command and wait for the installer to finish. If they're already installed, continue to step 2.

   ```sh
   xcode-select --install
   ```

2. Clone the project and run the installer. This skips the two large preview videos, which are optional for playback on your Mac.

   ```sh
   GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/RobertMCarr/Vice-Beach-Animated-Wallpaper.git
   cd Vice-Beach-Animated-Wallpaper
   ./install.sh
   ```

3. Wait for **Installed** in Terminal, then follow the setup for your Mac below. The installer builds and tests the scene locally and installs it for your account. Keep the project folder for updates and removal.

## Set up the wallpaper and screen saver on macOS 26 or later

1. In the app that opens after installation, click **Open Wallpaper Settings…**. You can also open **System Settings → Wallpaper**.
2. Select **Vice Beach Animated Wallpaper** as your wallpaper. Open **Screen Saver…** and select **Vice Beach Animated Wallpaper** there too.
3. Return to the app and choose **Palma Motel**, **Marina** or **Random on Play**. Wait for **Selected**. You can close the app.
4. Press **Control–Command–Q** to lock your Mac and see the animation. Unlock to return to the still desktop. To change when the screen saver starts automatically, open **System Settings → Lock Screen**.

**Only one thumbnail in Settings?** Both scenes share one entry. Press **Command–Space**, search for **Vice Beach Animated Wallpaper** and open the app to change locations. You can also find it in `~/Applications`. If the app says it's waiting to connect, select Vice Beach in Wallpaper settings first.

**Random on Play** picks one location each time a session starts. The same location can appear twice in a row. The app's choice applies to both wallpaper and screen saver. Choose **Use System Settings** to let macOS control the selection again.

## Set up the classic screen saver

On macOS 12 through 15, the installer opens screen saver settings. On macOS 26 or later, you can choose the classic saver alone by running `./install.sh saver` in place of `./install.sh`. Use only one installation mode at a time.

1. Open **System Settings → Screen Saver**. On macOS 12, open **System Preferences → Desktop & Screen Saver → Screen Saver**.
2. Find **Vice Beach Animated Wallpaper** under **Other** and select it.
3. Open **Options** to choose a location or **Random on Play**, then use **Preview** to test it.

The classic saver leaves your desktop wallpaper unchanged.

## Update or remove

Run these commands in the project folder. If you opened a new Terminal window, type `cd` followed by a space, drag the project folder into Terminal and press Return.

**Update** the default installation with the following commands. If you chose the classic saver on macOS 26 or later, use `./install.sh saver` for the second command.

```sh
GIT_LFS_SKIP_SMUDGE=1 git pull --ff-only
./install.sh
```

**Remove** Vice Beach by choosing another wallpaper and screen saver in System Settings first, then running the uninstaller.

```sh
./uninstall.sh
```

## Development and credits

The wallpaper uses Apple's private WallpaperExtensionKit. A macOS update can change the interface and break compatibility. See the [scene production and rebuild guide](LOCATIONS.md) and [macOS integration notes](LEARNINGS.md) for details. To use the local browser previews, install Git LFS and run `git lfs pull` to download the videos.

Vice Beach builds on the Neon Causeway engine. [Phosphene](https://github.com/kageroumado/phosphene) and [MagicWall](https://github.com/davidullo/magicwall), both MIT licensed, helped document the wallpaper extension mechanism.
