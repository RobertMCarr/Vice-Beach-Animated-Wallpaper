# Palma offline lighting studies

Open either Palma-day.blend or Palma-night.blend in Blender 4.5 LTS. Both scenes contain editable geometry and packed textures. Camera A uses a 100 mm perspective lens at 25° elevation with optical depth of field. Cycles traces illumination, transmission and reflections. The compositor adds a glow around bright light sources.

From the repository root on a Metal-capable Mac, run `./cycles.sh day draft` or `./cycles.sh night draft` to generate a 960 × 600 test image under build/. The script looks for Blender.app in build/ and then /Applications. The Blender application itself is outside version control.

Run `./cycles.sh day` and `./cycles.sh night` to regenerate the full scenes and 2560 × 1600 PNGs in Renders/. These commands regenerate the corresponding .blend files from Python. Save hand edits under a different name first.

- palma.py sets up the materials, curved lobby, motel rooms, street and pool.
- street.py builds the pavement, crossing, drains and reflected light sources.
- lobby.py creates the entrance, reception fittings and neon tubes.
- waterfront.py extends the side street to the waterfront intersection and builds the promenade, docks and planting.
- environment.py imports [the Poly Haven assets](../Palma/Assets/README.md) and builds the palms, planting and courtyard details.
- coupe.py generates the sports car using subdivision surfaces.
- camera.py defines the shared production and study camera settings.
- render.py configures the camera, lighting, compositor and file outputs.

These are static offline scenes. They do not replace the native Metal renderer or install a wallpaper or screen saver.

For a front three-quarter close-up, run `./cycles.sh day detail` or `./cycles.sh night detail`. Add `draft` for a quick test. Detail renders leave the wallpaper camera in the saved files unchanged. Move the complete car via the parent empty named **Palma | 1986 liftback**.
