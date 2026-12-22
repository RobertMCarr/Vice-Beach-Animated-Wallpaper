# From a concept to a live location

The two reference paintings are [Palma](Concepts/Palma.png) and [Marina](Concepts/Marina.png). The finished [Palma film](Renders/Palma.mp4) and [Marina film](Renders/Marina.mp4) compress each 30-minute lighting cycle into 24 seconds. The installed renderer uses the normal clock. Both locations target 60 fps during motion. The renderer adjusts moving resolution to GPU load, then draws the held desktop at full resolution.

Marina uses the same seven civilian vehicles as Palma. A westbound customer can turn off the causeway, stop beside the east dispenser for 12–23 seconds and rejoin traffic. The hose and meter follow the same scene clock as the wheels. A police pursuit can pass while the customer is stopped. A separate speeder can pass after the merge. The 24-second preview shortens the stop and shows a pursuit at 11.5 seconds and a solo speeder at 19.5 seconds. Run `build/check-traffic stress` after a build to check both routes across 128 sessions.

## Production plan and how it was applied

| Step | Palma Motel | Marina | Check before moving on |
| --- | --- | --- | --- |
| 1. Identify the composition | Courtyard pool, staircase and yellow coupe, canal behind the roof | Coral service station with a rooftop MARINA sign, red coupe, ivory runabout, water to the right | Keep the landmark, car and water readable at Settings tile size. |
| 2. Block out in metres | Camera A looks down 25° with a 90 mm motion gate | A 108 mm lens looks down 29° from the southwest, framing 23 m at the target | Test 16:10 and 16:9. Check foreground silhouettes against the key subjects. |
| 3. Build the hero geometry | Curved corner, railings, pool deck, room doors, neon, detailed liftback | Rounded parapets, glass blocks, recessed entry, standing-seam canopy, pump hoses, displays, shop shelves, pier ladders and piles | Inspect both a lit and a shadowed side. Keep the car and pedestrian paths clear. |
| 4. Establish materials and light | Warm stucco, wet pavement, pool lighting, palms, flowers | Coral plaster, scanned paving, brass, teak, varied foliage, neon and berth lights | Render stills first. Compare the brightness of practical lights, roof detail and contact shadows in daylight and darkness. |
| 5. Revise the comparison | Lowered the original isometric view and opened the canal sightline | Moved the intrusive palms, angled the seawall and widened the view of the slips after the first study | Revisit the framing after the foliage is in place. |
| 6. Bake the static scene | Eight solar exposures and one storm exposure | Five solar exposures plus lightning | Check alignment with the depth buffer, including the waterline and thin foreground leaves. |
| 7. Animate moving elements | Road traffic, active pool, weather, wind and boats | Moored runabout, passing craft, wakes, shallow water, moving vegetation, rain, lightning and mist | Review motion in close-up. Match hull pose, wake, occlusion and reflected light. |
| 8. Integrate playback | Preserve the original Settings identifier | Add a second pipeline and a dedicated thumbnail | Verify Settings decoding, lock, sleep, saver handoff, snapshot, unlock and random selection. |
| 9. Deliver | Retain the original film and installed choice | Export the film, compare native frames at 0 and 1800 seconds, then install | Watch the endpoints and check device timings. Recheck both locations when changing shared code. |

## What is live

Cycles provides the architecture, parked cars, materials, lighting and shadows. Metal blends the lighting states, evaluates weather and water, and traces the boats and their reflections. The shared canal reflection source is an off-camera waterfront built from the Palma assets. Marina uses a depth and foliage map to keep the moving water behind the docks and vary wind response. Palma has its own moving foreground palm meshes and road traffic. Marina's coupe remains parked, as in the painting.

The solar clock reaches sunset at minute 5 and dawn at minute 25. Wind, boat passages and weather retain their own timing. The 24-second films use reproducible event schedules. Actual runs vary with the session seed.

## Select a location

Select **Vice Beach Animated Wallpaper** in **System Settings → Wallpaper** and **Screen Saver**. A single thumbnail is enough. Press **⌘ Space**, open **Vice Beach Animated Wallpaper**, then choose **Palma Motel**, **Marina** or **Random on Play**. The app controls both surfaces. Choose **Use System Settings** to return control to macOS.

Random uses one bit of the shared session seed to pick a location with equal probability. Consecutive runs can match. Unlock holds the chosen frame and session seed. Settings previews leave the held seed alone. The classic saver has its own location setting in Options.

## Rebuild and review

For a Marina traffic change, run `"./Render and Install Vice Beach.command" --marina-traffic` from the project root. This rebuilds the Marina preview, tests and installs the wallpaper, and refreshes the stills using the existing lighting files and Palma video. Running the command without arguments also renders the Marina lighting and depth map in Blender and exports Palma again.

The baked resources are included. Building the extension doesn't require Blender. Run these from the repository root on macOS.

```sh
./build.sh wallpaper
./build.sh saver
./motion.sh
./motion.sh marina
build/render 0 1920 1200 build/marina-day.png 5 marina
build/render 900 1920 1200 build/marina-night.png 5 marina
build/render 1800 1920 1200 build/marina-end.png 5 marina
cmp build/marina-day.png build/marina-end.png
```

Open `build/preview.html` to compare both recordings. For geometry changes, use `./marina.sh draft` for the two studies and `./marina.sh` to bake all six exposures and the depth and wind map. Keep the camera and water elevation in `Scene/Cycles/marina.py` and `Scene/Marina/Marina.metal` aligned. The common materials and planting helpers live in `Scene/Cycles/common.py` and `Scene/Cycles/garden.py`. Palma's regeneration commands are in [the motion guide](Scene/Motion/README.md).

After testing, `./install.sh wallpaper` rebuilds the extension, installs it in the user's Applications folder and opens the Vice Beach Animated Wallpaper location picker.
