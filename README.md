# Indian Bike Simulator 3D

Bike-first 3D game for Android (armv7, 3 GB RAM phones) and the browser, built in **Godot 4.8**.
The city, village, highway and mountain roads are generated in code; the bike, traffic and the
rider are built at runtime.

## How to build

**Engine:** Godot 4.8 stable (`Godot_v4.8-stable_linux.x86_64`), OpenGL 3 (Compatibility) renderer.

**Run it:** `godot --path . scenes/boot.tscn`

**Web export** (this is what https://mohammadzama111.github.io/ibs3d/ serves):

```
godot --path . --headless --export-release "Web" web_build/index.html
```

**Android APK** (armeabi-v7a only, signed with the local debug keystore):

1. Export with the Android preset and `use_gradle_build=false` once, so the template unzips the
   project assets into `android/build/src/main/assets`.
2. Copy the same `assets/*` into `android/build/src/main/dataLib/src/main/assets` and delete any
   `dexopt/` folder there.
3. Turn `use_gradle_build` back on and run, from `android/build`:

```
./gradlew assembleStandardRelease \
  -Pexport_enabled_abis="armeabi-v7a|" \
  -Pexport_version_code=<vc> -Pexport_version_name=<version> \
  -Pexport_package_name=com.zamastudio.indianbikesimulator3d \
  -Pperform_signing=true -Pperform_zipalign=true -PdoNotStrip=true \
  -Prelease_keystore_file=$HOME/.local/share/godot/keystores/debug.keystore \
  -Prelease_keystore_password=android -Prelease_keystore_alias=androiddebugkey
```

`.godot/exported` caches compiled `.gdc`. If a script change does not reach the APK, compare the
payload's `world_builder.gdc` md5 with the previous build before shipping.

## Checks that must pass before a build ships

| Check | Command | What it proves |
| --- | --- | --- |
| Tests | `godot --path . --headless scenes/tests.tscn` | input map, quality tiers, save round-trip, bike + camera, shop kinds, HUD layout (66 checks) |
| Window guard | `godot --path . --headless scenes/wincheck.tscn` | every building has window quads on **all four** faces, and none sit inside the wall. Exits 1 if not |
| Draw cost | `godot --path . scenes/tdraw.tscn` | draw calls, objects, primitives for the whole world |

## Look-dev scenes

| Scene | Use |
| --- | --- |
| `scenes/abstill.tscn` | same-camera still of the city (`-- <tag> <quality> <hour>`, `IBS_FREEZE=1`, `IBS_CAMOFF`, `IBS_CAMROT`) |
| `scenes/hudshot.tscn` | live HUD over the city at any window size |
| `scenes/bikeshot.tscn` | close-up of the bike and rider (`-- <tag> <quality> [dist] [height]`, `IBS_RIDER_VARIANT=1..3`, `IBS_SILHOUETTE=1`) |
| `scenes/topdown.tscn` | layout view from above |

## A lesson this project paid for

**When you replace painted texture with real geometry, check every line that hides that thing.**
The building walls used to carry their windows painted into the facade tile. When the tile became
plain plaster and the windows became real quads, one leftover line -
`win_batch.visible = hours < 6.3 or hours > 18.6`, kept from the texture days - still hid the quads
in daylight, so every building in the city looked bare and the quad count still said 110-120 each.
Counting was not enough: a second bug had put one whole face's windows on the opposite wall through
a double negative (`n * (half + 0.07)` with a negative `half`). The guard now checks position, not
just count.
