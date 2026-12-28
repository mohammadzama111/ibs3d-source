## 27 Dec 09:37 IST - 0.4.62 (vc84) built, pushed, curl-verified

TERRAIN KA ASLI KARAN (do bug, dono milke "grey concrete" bana rahe the):
1. `_build_mountain()` ke triangle ki winding ulti thi -> saare normal NEECHE. Pahad suraj ki roshni
   leta hi nahi tha, sirf ambient. Isi liye vertex colour ka koi asar nahi dikhta tha (red aur
   green probe dono grey aaye the - rang ka masla nahi tha, roshni ka tha). Fix: har triangle ka
   winding check karke upar-facing banaya, phir `st.index()` + `st.generate_normals()`.
2. Fog density 0.0014 ghat (300-1000 m door) ko 35-75% dhul deti thi. Ab: Low 0.0008, Med 0.0006,
   High 0.0004, Ultra 0.0003.

SABOOT (desktop llvmpipe, quality index 2, 640x360): q_z260roadA (pehle, flat grey-blue) vs
q_z262farfog / q_z271finalghat (baad me, hari dhalan + sadak + ped + patthar). City day/night,
village, highway - teeno fog 0.0004 par check kiye (q_z264, q_z265, q_z267, q_z269): koi jagah
flat ya khaali nahi lagi, highway par toll plaza ab door se dikhta hai.

LAKE 0.4.62 ME NAHI (parent, 09:33): kinara hard cut, paani flat. `_build_lake()` code maujood
hai, `world.gd` me call comment out hai. Agle build me.

HORN TEST: `_test_bike_and_camera()` me do naye check - horn ka stream maujood hai, aur
`horn()` player ko play karwata hai. TESTS 42 passed, 0 failed (maine khud chalaye).

APK: 38,549,657 B, sha256 a95cf73e6cd184ea7c0e9970e0e53ccede0eac79f59cfa7440e8c9ca6187995e,
vc84, armeabi-v7a only, world_builder.gdc 132,544 B md5 0cc74a01986c220a00529ae5622b8b11.
LINK: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.62-armv7.apk
(curl: HTTP 200, content-length 38,549,657, first 2 bytes PK). USER KO NAHI BHEJA - 0.4.61 ka
phone jawab aana baaki hai.

# STATUS — 09:22 IST, 27 Dec 2026

## 0.4.61 (versionCode 83) — LIVE, static prop batching
- APK 38,545,561 B, sha256 1abbc01c9bb828b1350e33c08e39321e312d08cfcc6af37b4feec68b0fac8902, armeabi-v7a only. world_builder.gdc 129,386 B, md5 c04b0ca6aacededd6999abdac652d77b. Tests 40/40.
- `batch_static_props()` in world_builder, called from world.gd right after `_batcher.flush(self)`. Groups auto-named (@) MeshInstance3D by SOURCE MESH PATH (generated meshes: material + face count + aabb size), skips anything under a scripted node so traffic/bike/moving props keep their nodes. 999 props -> 371 MultiMeshes.
- Result: MeshInstance3D 1284 -> 285, nodes 7108 -> 6496, draw calls 638 -> 519, static memory 114.6 -> 115.6 MB.
- Gotcha: grouping by mesh instance id gives one group per prop (each instantiate makes its own mesh copy) - useless. `Mesh.surface_get_array_len()` does not exist in Godot 4; a runtime error there silently aborts the whole function.

## ANSWERS TO THE PARENT'S TWO QUESTIONS
- The big grey area in the ghat frame is NOT water: setting mat_grass albedo to red left it grey (only a small patch turned red), so it is MountainTerrain. Water exists only as `_pond()` discs. The grey comes from the height colour ramp (#4a6b3a -> #7d7466, smoothstep 0.30-0.86) with the road at h~0.59, plus a very subtle noise grain.
- Textures: all 7 unique textures are small and generated (3x64, 3x256, 1x512, RGBA8 uncompressed, ~2.4 MB with mipmaps). The 20.7 MB texture memory is sky/shadow/font buffers, so there is no oversized lossless texture to shrink.

# STATUS — 09:17 IST, 27 Dec 2026

## 0.4.60 (versionCode 82) — LIVE, first load/RAM pass
- APK 38,541,465 B, sha256 0e3ce0cf98fb784b4f11d65a40ef64cb12973c39663d18b1d822626081ea0637, armeabi-v7a only. world_builder.gdc 126,727 B, md5 635824890c51157bb0dc5f55ebe9cc86. Tests 40/40.
- Change: ghat road grass one clump per side (was two). Nodes 9176 -> 7104, static memory 122.9 -> 114.6 MB, world build 1439 -> 1370 ms.

## LOAD / PERFORMANCE BASELINE (IBS_LOADTIME=1 in shot5.gd)
- World ready (bike spawned): 1.37-1.48 s on this desktop. First frame 7.5-28 s under llvmpipe (software rendering, NOT a phone number).
- Static memory 122.9 MB; nodes 9176; MeshInstance 1284; Label3D 158; lights 9.
- 492 unique materials, 7 unique textures, 20.7-22.9 MB texture memory.
- Per frame: 617-662 draw calls, ~1.16M primitives.
- Heaviest: grass_large 2x1030 inst x149 tris = 306k tris; CityShopFronts 94,380 tris in one mesh; CityLampPools 25,400; CityLampPoles 15,672; RoadMarkings 13,360.
- NEXT (awaiting parent): merge small props per material to cut draw calls (est. 617 -> ~350), then look at CityShopFronts.

# STATUS — 09:09 IST, 27 Dec 2026

## 0.4.59 (versionCode 81) — LIVE, hoarding night contrast
- APK 38,537,369 B, sha256 9859d56107652b44a14d740332a5adb6a309c852791e2653a9e0dab2d802b357, armeabi-v7a only. world_builder.gdc 126,767 B, md5 b6dd8380dcf65bfecf33102856ccd37a. Tests 40/40.
- Backlit face colour: brand colour `lightened(0.08)` (was 0.30) so the panel stays a deep blue; the name label is cream #fff2d2 (was #fdf6e6).
- Measured (night, 960x540, quality 2, panel region x 350-610 y 215-320): panel median 146.0 -> 100.3, text p95 235.7 -> 231.0, text/panel contrast 1.59 -> 2.24, panel vs wall 3.4x -> 2.09x, frame mean 56.7.
- Renders q_z211night, q_z212night; hoard_night3.png zoom.

# STATUS — 09:08 IST, 27 Dec 2026

## 0.4.58 (versionCode 80) — LIVE, hoarding text fit + backlit fixed
- APK 38,537,369 B, sha256 677e944881aaf8673f1497dc865dcf300e01351d875aa40e0025dc695a8ee963, armeabi-v7a only. world_builder.gdc 126,769 B, md5 21454520409c83b186f60c4187727d58. Tests 40/40.
- Text: fixed font size replaced by per-name fitting. Each Label3D's width comes from `ThemeDB.fallback_font.get_string_size(text, LEFT, -1, font_size).x * pixel_size` (Label3D.get_aabb() returns 0 at add_child time, so it cannot be used). Allowed width = 7.0 * 0.84 = 5.88 m, so at least 8% of the panel stays empty each side. Measured: ZAMA TYRES 4.31, SHREE OIL 3.56, NH-44 DHABA 4.84, RATHORE STEEL 5.50, BISLERI 2.56, AKBARPUR 3.78 -> every name fits, widest leaves 0.75 m (10.7%) each side. Text is centred on the panel (x = 0), not on the block.
- Brand block: panel body now light neutral #d9d3c6, brand block proud (dark 0.16 m frame behind, block 0.06 m proud), centred, 6.0 m wide, so the block edge is visible against the body.
- Night glow: emission 0.8 -> 1.1, spill alpha 0.10 -> 0.16. Glow colour is the brand colour `lightened(0.30)` in sRGB, NOT srgb_to_linear (the linear conversion made the unshaded face as dark as the panel, which is why no glow showed at first; lightened(0.62) washed the panel to white and killed the art).
- Measured at night: panel patch mean 157.4, wall behind 46.7, frame mean 61.1, only 4.16% of the frame is brighter than the panel (lamp bulbs and lit windows). The building is not brighter, so lamp energy was left at 8.0.
- Renders q_z207day (day), q_z210night; combined z207_210.png and hoard_zoom.png.

# STATUS — 09:05 IST, 27 Dec 2026

## 0.4.57 (versionCode 79) — LIVE, hoardings rebuilt
- APK 38,537,369 B, sha256 047e8cc246614b010c60e04c962c2abb23b755ac842690325635e817dcc25667, armeabi-v7a only. world_builder.gdc 125,903 B, md5 b39d58617bd1e7e34f01a6b00d08f9d3. Tests 40/40.
- Geometry: legs 3 m, panel 7.0 x 3.0 with the bottom edge at 3.0 m (was 6.6-10.8 m), brand colour block covering 72% of the panel, name at pixel_size 0.0072 (~65% of panel width), tagline under it, both centred inside the block.
- Backlit: the old glow quads were written into `_board_st`, which is already committed by the time `_build_hoardings()` runs, so they never existed. Now `CityHoardingGlow` (own unshaded emissive surface) + `CityHoardingSpill` (additive, alpha 0.10) on the wall behind; both toggled in `set_night_facades()`.
- Vertex colours are read as linear, so the hoarding colours are passed through `srgb_to_linear()` or the panel renders washed out.
- Renders q_z204day / q_z205night at camera `0 1.7 25 -> -11 4.5 25` (960x540, quality 2); combined z204_day_night.png.
- Open: at night the panel is lit but not clearly the brightest thing (the lamp-lit wall competes). Parent's call whether to raise glow emission 0.8 -> 1.1 and spill 0.10 -> 0.16.

# STATUS — 09:02 IST, 27 Dec 2026

## 0.4.56 (versionCode 78) — LIVE, lamp pool decals on
- APK 38,533,273 B, sha256 19bf7e026ef3abfd66dd4dcab38528300891fb6f2a158ed750d17cc211954c64, armeabi-v7a only. world_builder.gdc 124,533 B, md5 ef218fe2dade4bd6a94f9bcc8bfda139. Tests 40/40.
- ROOT CAUSE of the invisible decals: `_add_lamp_pool()` placed the mesh at `pos.y + 0.06` while the footpath top is 0.17, so every pool was buried under the pavement. Now y = pos.y + 0.20.
- Decal rebuilt: 3 concentric rings (0.6 / 3.4 / 6.6 m), vertex alpha 0.30 -> 0.13 -> 0.0 at the rim, additive blend, colour (1.0, 0.72, 0.42), unshaded, cull disabled. Material now uses vertex_color_use_as_albedo.
- `pools_off` flag + env `IBS_POOLS=0` for the A/B; night toggle respects it.
- Lamp energy default 9.75 -> 8.0 (decal now carries the pool).
- Measured (camera `-20 2.5 20 -> -9 0.1 10.9`, hour 21, 640x360, probe 9x9): under lamp 1.365 (no decal) -> 2.245 (decal, 9.75) -> 2.158 (decal, 8.0) -> 2.070 (decal, 6.5); frame mean 61.18 -> 68.08 -> 61.54 -> 58.85. Chose 8.0: same total light as before, redistributed into pools.
- Renders q_z190..q_z199 (moved out of build/ to /tmp/renders to keep exports fast); comparison z199_vs_z198.png, pool_zoom.png.

## BUILD NOTE
`build/` had 782 PNGs / 150 MB inside res:// and the Android export's filesystem scan timed out repeatedly. All renders were moved to /tmp/renders; the export then took 32 s. Keep build/ small or write renders outside res://.

# STATUS — 08:48 IST, 27 Dec 2026

## 0.4.55 (versionCode 77) — LIVE, warm street lamps
- APK 38,533,273 B, sha256 d72ed3a3c0bcdedf7cdf310159aece8b856815849e43cd18ad102e86ff0be9d5, armeabi-v7a only.
- world_builder.gdc 124,045 B, md5 5c3f6857ec9db1b0fe768a9451eae245. Tests 40/40.
- `world.gd`: lamp colour now `_lamp_color()` default Color(1.0, 0.72, 0.42) (was #ffd9a0) and `_lamp_energy()` default 9.75 (was 6.5); env overrides IBS_LAMPCOLOR / IBS_LAMPENERGY remain for tests.
- Measured same-frame A/B (640x360, quality 2, hour 21, camera `-2 3 30 -> 0 0.3 6`, bike (0,0,10.9), 9x9 probe):
  - baseline: r-b under lamp 0.161, r-b 10.9 m away 0.042, frame mean 45.76
  - warm only: 0.234 / 0.073 / 42.68
  - warm + 1.5x energy: 0.293 / 0.125 / 48.02
- Renders q_z186base, q_z187warm, q_z188warm15; side-by-side z186_vs_z188.png.
- Still true: the pool is small and soft; lamps sit ~12 m from the road centre on the kerb, so the strong pool lands on the footpath and the asphalt only gets falloff. Next candidate: baked pool decal per lamp on the road (CityLampPools exists, visible = false).

# STATUS — 08:31 IST, 27 Dec 2026

## ROAD LIGHT: pool nahi hai, proven (parent right)
In-render probe added to `scripts/tools/shot5.gd`: env `IBS_ROADPROBE="x,z;x,z"` (or `auto`) projects a world point to screen via the render camera and averages a 9x9 pixel patch, printing RGB, sum and ratio. Env `IBS_ROADTEST=1` sets mat_asphalt albedo 0.85 / roughness 0.5 for a material test. `IBS_HEADPROBE=1` samples 5 m and 10 m in front of the nearest TrafficVehicle.

Measured (quality 2, 960x540, hour 21, asphalt at x=-7, lamp z=10.9 vs midway z=0):
- normal energy 6.5: P0 0.340 / P1 1.051 -> ratio 0.32
- energy 40 (6x): P0 0.675 / P1 1.160 -> ratio 0.58
- asphalt white albedo: P0 0.889 / P1 1.259 -> ratio 0.71
Ratio < 1 means the point under the lamp is DARKER than midway: no pool.

Runtime light dump: `LIGHT 0 pos=(-44.0, 6.1, 10.9) e=6.5 vis=true range=25.0 att=1.0 cull=4294967295` — placement, range and cull mask are correct.

Material responds (white albedo raised the same pixel 0.340 -> 0.889), so the road is not unlit; the light amount is the problem. Raising energy is not the fix (13 changed 0 road pixels; 40 gave no pool).

NEXT HYPOTHESIS: per-vertex lighting on the big ground/road mesh. Test: one light 2 m above the road (pool appears => attenuation/distance; still nothing => vertex shading), plus dump mat_asphalt shading_mode and ground vertex density. Likely fix: subdivide the road mesh, or (cheaper on a 3 GB phone) baked pool decals — `CityLampPools` already exists in world_builder but `visible = false`.

Headlight probe incomplete: nearest van was 48 m away and both probe points fell outside the frame. Re-run with a vehicle near the camera.

Renders: q_z170probe (probe offscreen, first attempt), q_z171probe, q_z173base, q_z174white, q_z175road, q_z176white, q_z177e40 (+ q_z177mark with the sampled points circled).

## HOARDINGS — parent's three fixes (pending, after road light)
1. Panel and text must be emissive at night, with a soft spill on the wall behind; today only a blue border glows.
2. Panel art: brand colour block, name at least 60% of panel width, small tagline below, text inside the block.
3. Placement: 3-4 m kerb-side at eye height, not 6.6-10.8 m up (today it reads as hung on the building).

# STATUS — 08:08 IST, 27 Dec 2026

## 0.4.54 (versionCode 76) — LIVE, hoardings
- APK 38,529,177 B, sha256 ae515d96a817b40f72a6db40419fb989442f927844d73db2dfcfb56e373993b3, armeabi-v7a only.
- world_builder.gdc 124,006 B, md5 fae105ec611d4a82d04941c86ffc01c4.
- Tests 40 passed / 0 failed. Pushed and curl-verified (200, content-length 38529177, PK).
- `_build_hoardings()` called from `_build_city()` before the "city parked bikes" print. 36 hoardings on city-block kerbs: `hx = r.position.x + (2.0 if side>0 else r.size.x - 2.0)`, `hz = r.position.y + 16 + (idx%5)*17`, yaw +-90, legs 7 m at +-3.3, panel 9.0 x 4.4 centred y 8.7, bright border bars, glow quad 8.8 x 4.2 at y 6.6..10.8 into `_board_st` with `col.lightened(0.55)`, 18 Label3D names (font 96, pixel_size 0.0105, y 8.7, yaw+180). Surfaces CityHoardingFrames (mat_metal), CityHoardingPanels (mat_vc).
- Renders q_z167hday / q_z167hnight (camera `0 1.7 25 -11 7.5 25`, quality 2).
- NOTE: a debug `print("hoardings: ", idx, ...)` and an empty `_build_hoardings_marker()` stub are still in world_builder.gd; remove next edit.

## 0.4.53 (versionCode 75)
- Shop board glow: 3x2 vertex-colour gradient (5-8% tube warmth), awning overlap proven byte-identical (q_z161noawn).

## Lamp pool investigation (08:00-08:08)
- Parent asked whether the dark road in q_z162walk is intentional or a lighting defect.
- Probe: energy 6.5 -> 13.0 on the same frame (q_z168lamp1 vs q_z168lamp2). Road band byte-identical (mean 24.13, p99 44, max 90 both). Energy x2 only blew out a distant wall pixel to white.
- Cause: `world.gd::_update_street_lights()` keeps 5 OmniLight3D and shifts them to the 5 lamps nearest the BIKE every 0.4 s. In that frame the bike was ~74 m from the camera, so no light was in frame.
- Proof q_z169lamp3 (same camera, energy 6.5, bike hidden but parked near the camera): road mean 24.13 -> 34.06, max 53 -> 73, visible warm pool. Not a game defect; only the nearest 5 lamps are lit at any time (phone budget).

## 07:45 IST - 0.4.52 (vc74) SHIPPED: shop board glow FIXED - the quad was inside the building

The magenta probe from the last run is what cracked it: `mat_board_glow` set to (1,0,1) put ZERO magenta pixels
anywhere in the shop-close night frame, while the `CityShopBoardGlow` node was visible with a city-wide AABB. The
mesh existed, the material was right, and nothing reached the screen.

Root cause: `_shopfront()` measures z from the shop centre with the street on the +side (`zf = side * (foot*0.5
+ 0.03)`), and the shop name Label3D sits at `zf + side * 0.12` - the street face. The backlit quad was emitted at
`zf - side * 0.12`, i.e. 24 cm behind that, INSIDE the building behind the painted board. It has been invisible
since it was written. Not winding, not culling, not the material.

Fix: quad moved to `zf + side * 0.12` and made two-sided (shops on the other side of a block face the other way).
Then two refinements, both checked:
- Glow tinted with the board's own paint lifted towards white (`bc.lightened(0.55)`, vertex colour as albedo), so
  the bazaar keeps red/yellow/blue boards at night instead of every board turning cream.
- Board spill re-enabled: three nested quads on the wall under the board at `zf + side * 0.10`. It had read as one
  hard beige block before because `mat_board_spill` ignored vertex alpha (albedo alpha 0.16 flat). Now
  `vertex_color_use_as_albedo = true`, alphas 0.16/0.115/0.07, so the wall under a lit board gets a soft warm wash.

Renders: q_z157board / q_z157walk (glow only), q_z158tint (tint), q_z159spill / q_z159close (final: lit tinted
boards + wall spill, 6796 bright sign pixels in the close frame), q_z160dayboard (daytime - no glow, no spill, the
painted board and name are unchanged).

Build: 0.4.52 vc74, 38,525,081 B, sha256 358f6273..., world_builder.gdc 121,271 B md5 9c7f1354..., tests 40/40,
aapt2 vc74 / armeabi-v7a only, curl 200 + content-length + PK.

**Open:** hoardings, then vehicles after the phone test. No build has ever run on a phone.

## 07:25 IST - 0.4.51 (vc73) SHIPPED: footpath speck + damp patches removed; board glow still open

Owner's call: the speck dots sat on the noise grid at even spacing, so they read as a pattern, not dirt. Removed
the speck layer and the damp patches entirely from `_worn_texture()`; what is left is broad tonal variation
(m 0.10, fine 0.05) plus very light grit 0.03. Tile scale untouched (k = 1/5.5 m) as instructed. Pavement base
albedo #a6a6a3 -> #8f8f8a: the footpath was reading brighter than the asphalt, and concrete with dust is darker
than fresh asphalt. Verified crop_pave_after2 (same camera as the earlier before/after).

**Board glow - negative result, not shipped.** Tried `mat_board_glow.cull_mode = CULL_DISABLED` (the quad's
winding does put its normal on the wall side, so backface culling was a fair theory) and rendered the shop-close
night camera (q_z155board, -58 1.4 -4 -> -58 0.8 -12, hour 21): the board (RATHORE STEEL) is still dark, the
glow quad still does not show. So culling is NOT what keeps it dark. Reverted; tree has no cull change.
Next probes, in order: (1) force mat_board_glow albedo to magenta and re-render - if nothing turns magenta the
quad is not reaching the screen at all (winding degenerate or the mesh is empty at that spot); (2) if it does turn
magenta, the quad is there and the issue is brightness/occlusion behind the painted board box.

Build: 0.4.51 vc73, 38,525,081 B, sha256 97e2d48f..., world_builder.gdc 121,415 B md5 e9e5f005..., tests 40/40,
aapt2 vc73 / armeabi-v7a only, curl 200 + content-length + PK.

**Open:** board glow, then hoardings, then vehicles after the phone test. No build has ever run on a phone.

## 07:21 IST - 0.4.50 (vc72) SHIPPED: footpath grain softened

Owner's #2: at gameplay distance the pavement read as small heaps of dirt. `_worn_texture()` painted damp
patches wherever `m > 0.34 and f < 0`, which covered roughly a third of the surface at 0.22 strength, plus
speck/grit amplitudes 0.06/0.07.
Change: patches now `m > 0.58` at 0.10, speck 0.03, grit 0.05. Tile scale untouched (k = 1/5.5 m).
Verified on the same camera (ride day, IBS_BIKEPOS 7.5,0,53): crop_pave_before vs crop_pave_after. The change
is real but SUBTLE - the pavement still carries visible grain. If the owner still reads noise, the next lever
is the tile scale itself (k 1/5.5 -> 1/8) or dropping the damp patches entirely.

Build: 0.4.50 vc72, 38,525,081 B, sha256 45fa768b..., world_builder.gdc 121,260 B md5 848c06f5..., tests 40/40,
aapt2 versionCode 72 / armeabi-v7a only, curl 200 + content-length + PK.

**Open:** board glow (rotation, compare with the BUS STAND BoxMesh sign), then hoardings, then vehicles after
the phone test. No build has ever run on a phone.

## 07:16 IST - 0.4.49 (vc71) SHIPPED: the white trapezoid was a lane dash, not the beam

Owner's #1 was the headlight beam reading as a hard-edged white trapezoid. Measured, in order:
1. `spot_angle_attenuation` 2.2 / `spot_attenuation` 1.25 / energy 5.2 vs defaults: pixel-identical renders
   (q_z147soft vs q_z147hard). Those properties do nothing visible in this renderer.
2. Spot light off entirely: 12,119 sampled pixels change, so the light does light the road - but the trapezoid
   at (480,375) stays byte-identical (178,168,160). So it is not the light.
3. Bike hidden (IBS_HIDEBIKE=1 in shot5.gd): trapezoid still byte-identical (q_z149nobike). So it is not the bike.
4. The clean frame shows it: it is the centre-line lane DASH, lit by the street lamp 11.8 m away. The "notch" the
   owner saw is the end of the painted dash.

Fix shipped: road paint albedo #e6e6dd -> #c4c4b8 and `mat_marking` emission off at night (set_night_facades).
Night dash pixel 178,168,160 -> 126,117,107; road itself unchanged 35,37,46; day paint still 242,255,254 (q_z151paint,
q_z151paintday). The headlight beam is untouched because it was never the cause.

Build: 0.4.49 vc71, 38,525,081 B, sha256 89b38ae8..., world_builder.gdc 121,207 B md5 a654b26b..., tests 40/40,
aapt2 versionCode 71 / armeabi-v7a only, curl 200 + content-length + PK.

**Open next:** footpath texture noise (owner's #2: tile scale up or pattern lighter), board glow by rotation,
hoardings. Vehicles after the phone test. Still no build has run on a phone.

## 07:16 IST - headlight beam investigated, NOT shipped (parent's new #1)

The parent's read on q_z144ride is that the beam is a hard-edged white trapezoid. Measured before changing anything:

- `spot_angle_attenuation` 1.0 -> 2.2 and `spot_attenuation` 1.0 -> 1.25 (energy 4.0 -> 5.2): rendered
  q_z147hard and q_z147soft with everything else identical. **Pixel-identical output** at every sampled point
  (road centre column y=300..465 and row y=400 across the beam). Those two properties change nothing visible here.
- Headlight OFF (`light_energy = 0.0` both branches): 12,119 of the sampled pixels change, so the spot light does
  light the road - but the white trapezoid at (480,375) is byte-identical with the light off (178,168,160 in both).

**Conclusion: the hard white trapezoid is not the SpotLight3D at all - it is geometry or an unshaded material.**
So the parent's option (a), a gradient quad, is the right route, but the existing hard shape has to be found and
removed first, not softened. Next step: hide candidate meshes around the front wheel (HeadlightLens, any additive
quad) and re-render the same camera to find the owner, the same way a material recolour probe names a mesh.

Tree restored to exactly the shipped 0.4.48 values (energy 4.0, no attenuation overrides). No build, no push.

## 07:08 IST - 0.4.48 (vc70) SHIPPED: night lighting root cause + lamp density

**Root cause of the black night city (parent's point 1, the light budget suspicion):** the project's
gl_compatibility renderer had `rendering/shading/overrides/force_vertex_shading` at its default, i.e.
VERTEX shading. Per-pixel OmniLight pools were being computed per vertex, so a street light 6 m up lit
almost nothing on the tarmac. A/B with an injected test light at (3,5,58) energy 8 range 30:
- q_z137lamptest (default): no pool at all.
- q_z138lamptest (force_vertex_shading=false): a real warm pool + lit footpath.
That is one variable, same build, same light. The setting is now false in project.godot.

**Second, independent cause of "no lamp pool": lamp density.** `_build_city` placed one lamp per block
with a 50% chance, so lamp heads sat on a 120 m grid; the nearest lamp to the spawn was 113.3 m away
(log LAMPNEAR). With the 5-light pool keyed to the nearest lamps, the bike was never near one.
`_street_lamps_on_block()` now puts lamps every ~30 m on all four kerbs of every block (576 lamps),
batched into two merged meshes (`CityLampPoles`, `CityLampHeads`) so the density costs 2 draw calls
instead of 2 nodes per lamp. Nearest lamp to the spawn is now 11.8 m (log LAMPNEAR).
Street-light energy 4.2 -> 6.5, range 21 -> 25. Painted pool discs softened to r 3.8 / alpha 0.15.

**Proof shots (quality index 2, 960x540, llvmpipe):**
- q_z145lamp: bike on the road at riding height, lamp post + glowing head in frame, warm pool on the
  tarmac and footpath, lit windows, warm shop boards. Pixel check under the lamp (690,305): 52,44,39
  before the energy bump -> 77,65,51 after; off-pool road (880,330): 14,17,25 -> 34,31,32.
- q_z144day: same camera at noon, no daytime regression (lamps read as dark poles with amber heads).
- q_z144ride: gameplay night framing; lamp heads visible down both kerbs, road still reads dark between
  lamps because the pool only reaches ~10-20 m - the headlight dominates in that framing.

**Build:** 0.4.48 vc70, 38,525,081 B, sha256 3f2f56a5..., world_builder.gdc 121,432 B md5 41f7ca34...,
world.gdc 13,680 B md5 f18af41b... Tests 40/40. aapt2: versionCode 70, native-code armeabi-v7a only.
curl: HTTP 200, PK header.

**Still open:** board glow (parent's point 2: rotate the quad so its normal faces the street, compare
with the BUS STAND sign); hoardings; vehicles. Nothing has been run on a phone yet.

## 06:55 IST - night pass, NOT shipped (0.4.47 still live)

Parent's two points after 0.4.47:

1. My night proof shot was not proof: no lamp in frame. Correct. Checked the lamp table with a debug
   print: the nearest street lamp to the bike's spawn is 18.3 m away at (10.9, 6.9, 60.0), and the
   camera was looking the other way. A gameplay shot from behind the bike at spawn (q_z132ride) does
   show the bike, its headlight beam, traffic, the lit BUS STAND sign and the warm shop boards, but
   NO lamp pool anywhere in frame. Open question for the next pass: 93 lamp spots exist, the pool
   follows the bike, and yet no pool reads at 21:00. That needs its own probe before any more night
   work.

2. Board glow does not read. Probed the mesh at 21:00: node present, visible, one surface, AABB
   spans the whole city at board height, material applied through surface_set_material (so
   material_override being null is normal). Emission raised 1.0 -> 2.6 and cull set to disabled, and
   the board still does not out-shine the awning. Moving the quad 0.55 m off the wall made it appear
   as a thin bright line, which means the quad is being read almost edge-on from the street.
   A gradient spill built from three stacked alpha quads read as one hard beige block, so that was
   switched off again - it made the frontage worse, not better.

Not shipped, on purpose: none of this is verified, and shipping it would be exactly the
"adhoora live" the owner ruled out. 0.4.47 stays live. The working tree carries the unshipped
experiment with the spill disabled.

Next: probe the lamp pool first (why no pool at night), then redo the board glow as a proper
emissive plane parallel to the board with a real gradient (one quad with a generated gradient
texture, not stacked alpha quads).

## 06:48 IST - 0.4.47 (versionCode 69)

https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.47-armv7.apk
sha256 31f7ede978b97ed06ef695ee722b0ec0f75d35d28d4daf158b5fd214ee0e1579, 38,525,081 bytes, armeabi-v7a only.
gdc assets/scripts/world/world_builder.gdc 119,678 bytes md5 6077ee739e5d3698e9b8b127d2b4d35e (0.4.46 was 118,852 / 5b97dbb4...).
40/40 tests, aapt2 versionCode 69, raw URL 200 + content-length match + PK header.

Size note for the record: the APK total had been 38,520,985 for four builds in a row, which looked
like a fixed-size pad. It is real: md5 differs, the compiled script differs in size and md5, and the
entry region is padded to a fixed boundary (central directory sat at 38,469,632 in both 0.4.45 and
0.4.46). From now on every report carries the gdc size and md5 next to the APK size.

1. Shadow tint: sky fill 0.18 -> 0.26, shadow opacity 0.82 -> 0.76. One directional light makes a
   black hole; the blue fill is what puts the sky back into the shade.
2. Night ambient 0.11 -> 0.19 in day_night.gd. At 0.11 the city was black between the lamps.
3. Shop boards are backlit at night: a thin unshaded quad in front of each painted board (new
   SurfaceTool + mat_board_glow), hidden by day and switched on in set_night_facades with the rest
   of the night kit. No extra lights, so the 4-5 lamp cap is untouched.

Verified in the render harness at 21:00 with a debug print: glow node present, visible, and
_facade_lit true; q_z129shopnight shows the RATHORE STEEL board lit while the rest of the street is
dark (the lamp pool follows the bike, which the harness leaves at the camera).

Still not verified on a phone.

Next: more night work (lamp heads, window glow check on the street), then hoardings. Vehicles are
priority 1 after the phone test. Highway and ghat only after the phone test.

## 06:39 IST - 0.4.46 (versionCode 68)

https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.46-armv7.apk
sha256 7c8b164d61b7424d8c7db529c296873838a858864e9311d2ab0c33ff05f533f6, 38,520,985 bytes, armeabi-v7a only.
40/40 tests, aapt2 versionCode 68, raw URL 200 + content-length match + PK header.

Parent's five items after 0.4.45:

1. Shutter was the brightest thing in frame. It was one flat #8d9498 panel and the sun turned it
   near-white. Now six horizontal strips from #707c85 at the top to #454d54 at the bottom, ribs
   #4a5258. Sampled at the same pixel: (135,161,187) -> (76,97,120).
2. Awning ended in mid air with a white sliver: the valance's back face was col.darkened(0.55) of a
   near-white stripe. It is #33302b now and the end caps are closed in a dark canvas tone.
3. The black blob on the pavement was the thela's wheels: 0.68 m diameter, 1.04 m apart, so they
   read as a drum lying on the ground. Now 0.56 m, tucked under the deck, with an axle bar.
4. Cornice: overhang already trimmed to foot + 0.26 in 0.4.45 and the concrete darkened; the bright
   strip was the lit top face, which is what a lit concrete ledge looks like. Left as is.
5. BUILDINGS NOW CAST SHADOWS, cheaply. The buildings are batched into one MultiMesh per model for
   the whole city, so turning casting on would push every building in the city through the shadow
   pass. Instead each building drops a 12-triangle box with
   GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: it renders into the shadow map only, so
   the colour pass pays nothing and no cull-mask juggling is needed.
   Proof: q_z126pm at 16:00 shows the pavement in front of the shops in shadow; the same pavement at
   13:00 (q_z126far) is still sunlit.

Cost note, honestly unmeasured on hardware: ~500 proxy boxes = ~6000 triangles in the shadow pass,
plus one MultiMeshInstance. That should be cheap even on a 3 GB phone, but only the phone can say.

Next: night lighting (4-5 light cap by quality preset, shop boards), then hoardings. Vehicles
untouched. Highway and ghat only after the phone test.

## 06:33 IST - 0.4.45 (versionCode 67)

https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.45-armv7.apk
sha256 cbae6c28ca55c5a2f6c198714439ae43a789d93fa654edfd5d2962f88d3e1896, 38,520,985 bytes, armeabi-v7a only.
40/40 tests, aapt2 versionCode 67, raw URL 200 + content-length match + PK header.

The parent pushed back on 0.4.44: covering the model's white ledge with my own white band just moved
the problem. He was right about the mechanism, and the root cause was mine all along:

- The white "tray" at every floor is PAINTED INTO THE GENERATED FACADE TEXTURE: _make_facades()
  drew a 4 px sill in Color("#efe9dd") under all 24 windows of the 256 px tile, and the tile
  repeats, so every window row on every building got a white sill. That is why the magenta probes
  on my geometry never changed those pixels - they are texels, not vertices.
- Fix: sill is now t.darkened(0.34).lerp(#8d8678, 0.62) with a 2 px shadow line under it.
  Measured on the same columns: white-ish pixels in the building columns 46 -> 3.
- Shop frame/lintel was Color("#efe9db") and sampled (255,255,255) above the shutter; now #a9a396,
  samples (155,169,175).
- Concrete darkened: parapet/cornice/stair head #cdc6b8 -> #a49d8e, #a29a8b -> #837c6e.
- Cornice overhang foot+0.6 -> foot+0.26, because at a block corner it hung 0.3 m into empty air as
  a bright slab.

Renders checked by eye AND by pixel: q_z124far (facades, no white trays), q_z125shop (lintel grey).

Still not verified on a phone. Nothing has ever been installed on the owner's Infinix.

Next: night lighting (4-5 light cap by quality preset, shop boards), then hoardings. Vehicles
untouched. Highway and ghat only after the phone test.

## 06:25 IST - 0.4.44 (versionCode 66)

https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.44-armv7.apk
sha256 5dbf1cb42cc73f8097220d607381a437b9853d854beaa01f176b2f3c9613d3cb, 38,520,985 bytes, armeabi-v7a only.
40/40 tests. aapt2 versionCode 66. Raw URL 200, content-length match, "PK" header.

The parent said the white storey bands were still there and told me to MEASURE, not guess.

Measured (q_z116far, columns x=300/330/360):
- wall rows (168,208,224), pastel blue
- "white tray" rows (232,248,248) at every floor line
- probe 1: bands recoloured pure magenta -> those white rows did NOT change; my bands showed only
  2 px, buried behind something in front of them
- probe 2: EVERY piece of _building_extras geometry forced magenta (parapet, cornice, bands,
  balcony, AC, jali, tank, antenna, stair head) -> the white rows still did not change.
  The trays are the building MODEL's own white ledges and roof slab, not my mesh.
- probe 3: magenta rulers every 1.0 m up the wall gave the screen-to-height map (12.35 px/m at
  x=330). The model's ledges sit at 0.54 of the building height and at the roof line.

Fixes, verified by re-measuring the same columns:
- concrete band at exactly 0.54 h, 0.46 m tall and 0.62 m proud, covering the model's mid ledge
- parapet now starts 0.45 m BELOW the roof line so it covers the model's white roof slab
- white-ish pixels in the four building columns: 90 -> 46; the 46 left are the shop sign board and
  the cornice at the shop front, not the floors

Awning underside: the parent was right again. Sampled the underside in q_z122walk: light stripe
(207,233,238), dark stripe (111,57,57). The light stripe kept the canvas colour at 0.62 and sky
ambient put it back to near white. The underside is now one flat dark canvas tone (#3d3a34 tinted
by the canvas colour), and depth 1.8 m -> 1.35 m so it stops hanging out over the walk.

Sacks: rebuilt as a 10-sided belly, a narrow neck, a tie band and a few degrees of lean, instead of
a box. q_z123shop shows two bags with a tied mouth.

Still not verified on a phone. Nothing has ever been installed on the owner's Infinix.

Next: night lighting (4-5 light cap, shop boards), then hoardings. Vehicles untouched. Highway and
ghat only after the phone test.

## 06:12 IST - 0.4.43 (versionCode 65)

Built and shipped: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.43-armv7.apk
sha256 feb91bda52aaf2c2dad0eaa8627cf8306dbca7011d48911bb2a3ec1e8c3cc12b, 38,520,985 bytes, armeabi-v7a only (aapt2 dump badging).

Parent's instruction: the facades were clean but FLAT - "pastel cardboard" - so depth has to come from
GEOMETRY, not texture (texture detail is what produced the moire at 0.4.41).

What changed:
- `_model_height()`: the glb AABB scaled by the same footprint factor `_place_model` uses, so roof
  clutter sits on the real roof height instead of an assumed one.
- `_building_extras()`: parapet on all four roof edges (0.28 wide, 0.72 high), cornice over the shop
  board, storey bands on all four faces, balcony on every third building, AC unit on every second,
  jali on every fifth, and rooftop water tank / TV antenna / stair head.
- Storey bands were first 0.14 m of pale concrete and read as thin white wireframe lines at 30 m.
  Rebuilt at 0.26 m tall, 0.34 m proud, in dark concrete #7b7466, so they read as a shadow gap.
- `_shop_goods()`: crates with rims and slats, sacks, LPG cylinders (kirana/dairy), paint tins,
  steel rods, and a hand cart (thela) with two wheels and produce.
- Goods were first placed 3.8 m off the wall, in the same strip as the parked bikes, and read as a
  junk pile. Pulled back to 1.95 m, under the awning, against the wall.
- Steel rods were a 3.35 m shallow diagonal and read as a plank stuck on the shutter. Rebundled:
  six bars leaning under 20 degrees, base 0.7 m out, top on the wall at 2.4 m, two binding wires.
- Awning underside 0.3 -> 0.62 and the valance back face 0.28 -> 0.55.

Verified: 40/40 tests, aapt2 versionCode 65 + armeabi-v7a only, sha256 and size above, raw URL
returns 200 with a PK header. Renders at QUALITY 2 (shadows on) checked by eye: q_z116far
(storey bands as shadow gaps), q_z118shop and q_z118walk (goods against the wall, rod bundle,
awning underside).

Still not verified on a phone. No build has ever been installed or run on the owner's Infinix.

Next: night lighting for the city and shop boards, then hoardings. Vehicles untouched. Highway and
ghat only after the phone test.

## 2026-12-27 06:03 IST — 0.4.42 (vc64) facade moire + footpath dots + awning width
LIVE: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.42-armv7.apk
vc64, armeabi-v7a only, 38,512,793 B, sha256 d541b889e4c3acee1a90ef29653045a0bea010f5f829f1b40d402dee403aa350 (aapt2 + sha256 + curl 200 + content-length + "PK"). 40/40 tests PASS.

1. MOIRE (sab se badi cheez): wajah facade texture 64x64 thi - usme window sill 1 px aur floor band 1 px the, door se minify hokar zigzag ban jate the. Ab 256x256 (window 28x36 px, sill 4 px, floor band 3 px) + mipmaps + anisotropic. Same camera angle par before/after: q_z102far (zigzag) vs q_z109far (saaf). Ek attempt beech me ye bhi kiya ki window texture se hata kar asli quads lagaye - render me wo bare aur white dikhe aur kuch windows gayab ho gayi, is liye wapas texture par aaya (256 px par).
2. FOOTPATH DOTS: aggregate noise ke weights 0.18/0.24 se 0.06/0.07, range 0.63-0.96 se 0.735-0.93. Dots kam aur halke. Slab joints ko chhua nahi.
3. AWNING WIDTH: half-width foot*0.6 tha, yaani canvas shop front (foot*0.78) se 1.2x chaudi - padosi awnings mil kar ek canopy ban jati thi. Ab foot*0.36 (total 0.72x), har awning apni dukaan ke andar, beech me break.
4. NIGHT: win_batch quads aur night texture dono lit windows draw kar rahe the (double). Ab sirf texture; lit ratio 1/4 se 1/2 kiya.

KHULI: (a) koi build phone par install nahi hua - phone test owner se; (b) awning shade baked band hai, dynamic nahi; (c) buildings shadow map me cast nahi karte; (d) raat ka city abhi bahut kaala hai (street light pool bike ke paas hi chalta hai) - raat ki lighting agla kaam; (e) vehicles blob jaise hain, parent ne kaha abhi na chhedo.

## 2026-12-27 05:51 IST — 0.4.41 (vc63) shop pass 4: slab joints, awning slab + shade, bikes
LIVE: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.41-armv7.apk
vc63, armeabi-v7a only, 38,512,793 B, sha256 897c3dd02c23e52929e8704e6e7bbcf0547687af75651f2cc64a678d175ad0d3 (aapt2 + sha256 + curl 200 + content-length + "PK"). 40/40 tests PASS isi build se pehle.

1. FOOTPATH FLAT THA -> ab CONCRETE SLAB JOINTS hain: har 1.9 m par dono directions me 4 cm patli gehraayi wali line, geometry me (texture me nahi), is liye texture repeat se kabhi line-up nahi hoti aur tile pattern nahi banti. 8 m se bhi scale dikhta hai (q_z103shop).
2. AWNING SAFED CHAADAR -> ab asli slab: 6 cm front thickness, do side faces, neeche darker underside, 0.3 m latakti striped valance, 5 stripes do rang (canvas + cream 0.8 lerp), wall plate, do support rods.
3. AWNING KI SHADOW FOOTPATH PAR: shadow map on hai par 6 cm canvas depth-bias se shadow map me tikta nahi (bias kam karo to har facade par acne aa jata hai - dono render se proof, q_z102far me acne). Is liye awning ke neeche footpath par BAKED soft shade band lagaya hai (2 band, 30% alpha, unshaded, ek hi mesh). Ye asli dynamic shadow nahi hai - ye likh kar rakha hai.
4. BIKES PLANK JAISI -> ab frame triangle (steering head -> swingarm pivot -> seat rail), bhara hua engine block, tank aur usse oonchi seat, swingarm, raked front fork, mudguard, exhaust, side stand. Ek dukaan par 1-2 bike, poori kerb bharne ke bajaye.
5. Shadow bias experiment wapas liya (0.04/default) - facades saaf.

Renders: q_z92shop/q_z92far (joints, purane bikes), q_z94far (quality 2, shadows), q_z102far (bias 0.6 = acne, is liye revert), q_z103shop (final: joints + slab awning + shade + bikes).

KHULI CHEEZEIN: (a) koi build phone par install nahi hua - phone test owner se hone tak koi build "taiyar" nahi; (b) awning shadow baked hai, dynamic nahi; (c) buildings shadow map me cast nahi karte (batcher) - poore city me sirf bike/lamp ke paas shadow dikhega; (d) soft shadow filter quality 0; (e) render quality: shot5 ka pehla arg quality index hai - pehle sab render quality 0 (Low, shadows OFF) par ho rahe the, ab 2 (High).

## 2026-12-27 05:37 IST — 0.4.40 (vc62) shop pass 3: parent ke 4 naye defect + tests + lights
LIVE: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.40-armv7.apk
vc62, armeabi-v7a only, 38,504,212 B, sha256 d85a7300e03b1ecd3f1d5ba2cb163b087a76b044947e0d92b835ba31238bdde7 (aapt2 + sha256 + curl 200 + content-length + "PK")

1. CHECKERBOARD: repeat 2 m -> 5.5 m, har block ko apna random UV offset (padosi blocks kabhi line me nahi), texture ab mirrored repeat par (seam nahi), 512 px, teen noise layer + grit, broad blob wali layer hata di jo tile jaisa lagta tha. Grain footpath par crisp hai (q_z91shop).
2. STALL/BOX: wo bada plain grey box market stall nahi, BUS SHELTER tha — block ke +z kinare par pin tha, aur jin blocks par dukaan usi kinare par thi wahan 4.6 m ka shelter shop front se 2 m aage khada tha. Ab shelter hamesha doosre kinare par (jo shop row ke saamne nahi) aur carriageway ki taraf muh. Market stalls abhi poore band.
3. CRATES: wo do dark box asal me parked bikes the. Wheels ab aath-kone (round), tank/seat/mudguard/fork/handlebar/grip/mirror/headlight, side stand par 6-10 degree jhukav. Ab crate nahi, scooter lagti hain.
4. AWNING: stripes ab do rang (canvas + cream 0.55), front edge par hem, wall par shadow. 62% dukaano par hi.
5. STEEL/PAINT SHOP: shutter ki ribs vertical thi — is liye steel ki dukaan glass showroom jaisi lagti thi. Ab ribs horizontal (0.19 m), bottom rail, padlock hasp, zameen se rust. Half-pulled shutter par andar dark interior + shelf stock.
6. TESTS THEEK: scenes/tests.tscn ka script missing tha (res://tests/test_runner.gd). Naya headless runner likha: 15 input actions, 4 quality presets + light cap, save/load round-trip, bike setup + throttle/brake + 8 camera modes, shop kind vs shop name. 40 checks, sab PASS. Chalane ka tarika: godot --headless --path . scenes/tests.tscn
7. LIGHTS CAP: quality presets ab 4/5/5/5 (pehle 6/10/14/18), world.gd me hard cap 5 (2 slot headlight ke liye bache).

Renders: q_z85shop (checkerboard + box) vs q_z87shop (box gaya, bikes crates) vs q_z88shop/q_z90shop (grain) vs q_z91shop (final: shutter, bikes, grain).

KHAUL: (a) koi build aaj tak phone par install nahi hua; (b) 8 dynamic lights ab 4-5 par cap hain par 3 GB phone par still unverified; (c) soft shadow filter quality 0; (d) awning ka shadow wall par render me clearly nahi dikha - shadow map resolution se aage dekhna bacha hai.

## 2026-12-27 05:26 IST — 0.4.39 (vc61) shop pass 2: parent ke 5 defects
LIVE: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.39-armv7.apk
vc61, armeabi-v7a only, 38,495,867 B, sha256 71b9d51681eef577be6a46d0b8246a5e25e7fca31539810b14e124ff6d62b51b (aapt2 + sha256 + curl 200 + "PK" verified)

1. Pavement blurry -> _pavement() ab _quad_uv(..., 0.4) yaani texture har ~2 m par tile hoti hai (pehle poora footpath ek hi quad = smear). Naya procedural _worn_texture(): neutral grey 0.68-1.0, teen noise layers (coarse + fine + speckle), koi mitti patch nahi. Render q_z86street me grain crisp.
2. Awning hawa me -> _awning() dobara likha: shared SurfaceTool mesh CityAwnings, wall plate y 3.92 par deewar ke andar, canvas street ki taraf 1.5 m depth tak y 3.06 tak dhalta hai, niche valance + do support rods. Shadow casting ON.
3. Colours -> 6 faded tones (#a86b5a, #4f7a86, #bfa268, #6f7f5c, #9c6b78, #8f8a7a) ko #e6e0d2 ki taraf 0.3 lerp; sirf 62% dukaano par awning.
4. Pedestrian -> traffic_manager.gd: ped ab pavement par chalta hai, width*0.5 + 1.55 m centre-line se (pehle 3.2 m = dukaan ke shishe ke andar), y 0.16.
5. Shop types -> naya _shop_kind(idx) naam se 4 type: 0 khuli counter dukaan (andhera andar, counter, 2 goods shelf, 5 rangin boxes), 1 rolling shutter (poora ya 35% gira), 2 glass showroom (mullions, counter line, door), 3 chhota stall (patli opening, pavement par crate/table). Sign board y 4.38 par uthaya taaki awning plate se clear ho.

Renders: q_z84shop/q_z84street (pehle) vs q_z85shop/q_z85street/q_z86shop/q_z86street (baad me).

KHAUL: (a) koi build aaj tak phone par install/run nahi hua — owner install karega; (b) 8 dynamic night lights 3 GB phone par unverified; (c) soft shadow filter quality 0; (d) scenes/tests.tscn toota hua (res://tests/test_runner.gd missing); (e) RATHORE STEEL ke saamne ek market stall render me front dhak raha hai — agla pass me stall ko shop front se 3 m door karna hai.

## 2026-12-27 05:20 IST - 0.4.38 (vc60): city ground floor

- Blocks used to be one paved plaza with 1-3 buildings floating in the middle, so no street had a shop wall. Buildings now sit in a row on the block edge that faces the city centre: both blocks either side of a street front onto it. 3 shops per block, foot 9-19 m.
- Each shop: whitewashed frame, plinth, mullioned window with a door panel (or a rolling shutter every third shop), painted sign board, striped canvas awning (vertex colours, one mesh). 34 shops get a Label3D name from a 24-name list; the rest get a plain board (each label is a draw call on a 3 GB phone).
- 208 parked two-wheelers along the kerbs, built from boxes in the same vertex-coloured mesh. The bike glbs were tried first and rejected: they carry a rider and are authored lying down for the ride rig, so a raw instance stood on its nose.
- Block pavement now uses mat_footpath with a procedural worn concrete texture (neutral grey, 8 m tile), and the pavement is 1.4 m wider so the 0.45 m grass sliver along the kerb is gone.
- Counts printed by the build: "city parked bikes: 208  shop labels: 34".
- Renders: build/q_z84street.png (street), q_z84shop.png (shop front close), q_z84fp.png (in-game chase at spawn).
- Still no build installed on a phone. Village stays closed with its four parked items.

## 2026-12-27 05:04 IST - village approved and closed; one parked item for later

Owner approved 0.4.37 from four renders (q_z59vill, q_z59chowk, q_z60probe2, q_z62top) and closed the village. No further village builds until he asks.

PARKED FOR WHEN THE VILLAGE REOPENS (his words, from the overhead shot, do not do it now):
- The chowk junction disc is 18 m across (9 m radius) and eight roads meet at that one point. A village chowk has 3-4 arms, not 8, and an 18 m disc is bigger than a house. It reads fine from ground level, which is why it is not being touched now.
- When the village reopens: shrink the disc to ~5 m and delete the surplus arms.
- The three earlier open items stay parked too: road-edge alpha fade, junction disc/arm grass gap, q_z54vill fragment.

Next work: city ground floor (shop boards, awnings, scooters on the pavement, same mitti and edge treatment). Then highway/toll, then ghat. Still no build installed on a phone.

## 2026-12-27 05:03 IST - 0.4.37 (vc59): village lane loop narrowed

- "Village Lanes" (world_layout.gd ~111) width 6.5 -> 3.2 m. Grass skirt now `hw + clamp(hw*0.9, 1.0, 2.4)` so a narrow lane no longer sits inside a wide grass slab.
- Mitre clamp checked: `cosh` is floored at 0.35, so the clamp only shortens a corner spike (max 2.86 x half_width); the width through a turn stays exactly half_width because both edges use the same mitre vector. No pinch at corners.
- Probe proof: with the loop forced to 12 m the blue (mat_dirt) wedges grew ~2.7x in pixel area (22,858 -> 61,329 px at the chowk camera), so the wedges are this road and nothing else.
- Renders: build/q_z59chowk.png, q_z59vill.png (narrow lane, grain, converging edges), q_z60probe2.png (colour probe), q_z62top.png (overhead).
- Village is CLOSED by the owner from here. Open items stay as written in the 0.4.35 entry: road-edge alpha fade, junction disc/arm grass gap, q_z54vill fragment.
- Still no build installed on a phone.

## 0.4.26 (vc48) - 27 Dec 02:29 IST - item 4 traffic

Shipped: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.26-armv7.apk
38,441,879 bytes, armeabi-v7a only, sha256 05e337cf77c948b4bccae10d60e125d4648cadd7480975187e7cb1d93b5a9fe7

- `traffic_manager.gd`: `_player_circuit` = nearest circuit to the bike; spawn fills that circuit
  first from 14 m to 130 m, then other roads (30-190 m). Both lanes filled alternately; the
  minimum gap counts only inside a lane, because opposite-lane cars 7 m apart are the ones the
  chase camera can actually see beside the rider.
- `_recycle` returns cars to the player's own road ~110 m ahead instead of a random circuit.
- Fixed: recycle with no point ahead used to drop the car at a random point (often >260 m again),
  rebuilding its meshes every frame until the frame rate collapsed.
- `quality.gd` q1 traffic 10 -> 14, peds 12 -> 14.
- Harness: `scenes/fp.tscn` waits 11 frames now and prints VEHICLES/VEH distances.
- Open question: a close vehicle in the rear shot reads as a low flat deck (body + dark glass
  cabin may be blending). Check the truck/car geometry next run before calling it right.

Verified in renders: q_t18rear (rear + HUD, truck at ~20 m, auto + cars ahead), q_t19m3 (helmet FP),
q_t19m4 (handlebar FP), q_t19m3n (night FP, red car ahead). NOT verified: nothing on a phone.

## 0.4.25 (vc47) - 27 Dec 02:06 IST - first-person hands, second pass

Shipped: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.25-armv7.apk
38,437,783 bytes, armeabi-v7a only, sha256 523b5259d894f628e470789ec95d49820e660b54dd994b36d70297facb367a1e

- Owner rejected the 0.4.24 gloves: two brown panels, no hand shape. Rebuilt `_build_fp_hands()`:
  palm box on the grip, four fingers each two segments curling over the front of the grip, thumb
  tube wrapping the near side, forearm tube rising from below. Glove 0.32/0.19/0.10, fingers darker.
- `set_fp_view(on, hide_forearm)`; `bike_camera.gd` passes `mode == 4`. Handlebar mode hides the
  forearms (they read as dark wedges in the corners) and its camera moved to (0, 1.26, 0.68).
- Blue shape at the bottom of the FP frame is NOT the helmet: `Rider_mesh` prints `vis=false` in
  first person, and the only large visible bike mesh in that box is `Steer_mesh`
  (y 0.35..1.26 m, centre 0.80). It is the bar/tank body group.

Verified in renders (all from this build's code): q_f27rear (gameplay rear + HUD), q_f27m3
(helmet FP, day), q_f28m4 (handlebar FP, day), q_f27m3n (helmet FP, 21:00 night).
NOT verified: still nothing on a phone.

## 0.4.24 (vc46) - 27 Dec 01:55 IST - item 3 first-person camera

Shipped: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.24-armv7.apk
38,437,783 bytes, armeabi-v7a only, sha256 e222895a7fd1005ce70667a90767ed9d04b2f1fe55bbe506a024dd687075c2a9

- `bike_model.gd`: `fp_hands` + `_build_fp_hands()`. Two forearms (jacket colour, lightened 22%)
  and leather gloves (0.30, 0.175, 0.09) with a thumb block, placed on the grips at
  `(_grip_x, _bar_y, _bar_z)`. Built for both the glb path and the parameter path.
  `set_fp_view(on)` shows/hides them with the rider.
- Gotcha found: parenting them to `steer_pivot` put them 2 m in the air (that pivot carries the
  glb transform); `_model_bounds(steer)` is empty on the glb bikes, which is also why the posed
  rider never builds there. Bike-local space under `lean_pivot` is the correct parent.
- `bike_camera.gd`: Rider (0,1.30,0.34), Helmet (0,1.36,0.28), Handlebar (0,1.20,0.52); look
  targets 1.02 / 1.08 / 1.00 at z -8. Handlebar pulled back from z 0.16 so near geometry stops
  filling the frame.
- `scenes/fp.tscn` + `scripts/tools/fp.gd`: renders the real in-game camera, any mode, `IBS_HUD=1`
  keeps the HUD. Prints CAMMODE / RIDERVAR / PART / BIKEPOS / FPHANDS.

Verified in renders: q_f18rear (gameplay rear, HUD), q_f19m3 (helmet FP), q_f18m4 (handlebar FP).
NOT verified: nothing on a phone yet.

## 01:00 IST - 0.4.19 (versionCode 41) - seven broken glb bikes fixed by falling back, LIVE
Shipped: `ibs3d/ibs3d-0.4.19-armv7.apk`, 38,420,328 bytes, sha256 `c5b24adc...e592227d`, curl-verified (200, size, PK).

The bug: only `gully_100.glb` is authored in game space. The other seven (cheetah_200, dangal_250,
himalaya_400, nagari_160, rajwada_350, sultan_350, vajra_650) are in another frame - the bike lay on its
side with the wheels in the air and the rider sprawled beside it (see build/q_cheetahNow.png). Anyone who
bought a second bike saw that.

The fix: `_fit_model()` reads the frame off the bike itself (wheelbase = forward, the wheels' thin axis =
lateral, handlebars above the wheels = up), stands the model up, drops it on the road, and then applies a
wheel test: both wheels at the same height, one wheel radius above the road, wheelbase along z, no lateral
offset. A file that fails is dropped and `_build()` makes that bike from its parameters. Verified: cheetah
and sultan now render as complete upright bikes (build/q_k1Cheetah.png, build/q_k1Sultan.png); gully is
unchanged (build/q_k1Gully.png).

The rider is now placed from the bike's own geometry - wheel radius, rear wheel, handlebar ends - instead
of from the baked rider mesh, so it works on any bike. The baked rider is hidden.

Torso: shoulder caps and thinner arms are in (arms 0.064/0.052 against a 0.15 torso). The gully torso is
still a fairly solid mass; a chest/waist break is the next pass on the rider if the owner wants it.

Not verified: nothing on a phone. Of the seven, cheetah, sultan and vajra were rendered; the other four go
through the same fallback path but were not rendered one by one.

## 00:53 IST - 0.4.18 (versionCode 40) - posed rider, LIVE
Shipped: `ibs3d/ibs3d-0.4.18-armv7.apk`, 38,420,328 bytes, sha256 `855e7da9...cd17526be`, curl-verified (200, size, PK).

Why: 0.4.17 only recoloured the rider. The parent's read was right - the problem was posture, not colour. The
glb rider is a single baked static mesh with nearly straight elbows and knees, so it reads as a coloured mannequin.

What: `_build_posed_rider()` measures anchors off the glb rider's own vertices - boot soles (lowest 6 cm slab),
hands (front 7 cm slab), helmet top (max y) - then builds a rider with knees at about 95 deg and boots on the
pegs, elbows bent with gloves on the grips, torso leaning forward, shoulder caps, chest and knee spheres.
It is sanity-gated: if the measured anchors do not describe a rider, that bike keeps its baked rider.

Finding worth a cycle: of the 8 glb bikes, only `gully_100` passes the anchor gate. The other seven
(cheetah_200, dangal_250, himalaya_400, nagari_160, rajwada_350, sultan_350, vajra_650) measure feet about
0.5 m below ground, helmet top 0.34, hands at z about -2.1 - their `Rider` node does not contain a rider in
bike space. Not investigated and not changed. `scripts/tools/dbgmat.gd` prints the anchors for every glb.

Lesson: measure before building. Two failed attempts (editing the fallback builder, then building at the
procedural bike's anchors) both looked like garbage because the anchors were assumed, not measured.

Evidence: build/q_def1side.png and build/q_def1.png (posed) vs build/q_bikeSideH.png and build/q_riderTight.png
(baked), build/q_posedRear.png (posed, rear = default gameplay view), build/q_posedPlay.png (play distance).

Not verified: nothing on a phone. Only gully_100 rendered.

## 00:50 IST - 0.4.17 (versionCode 39) - rider look pass, LIVE
Shipped: `ibs3d/ibs3d-0.4.17-armv7.apk`, 38,412,136 bytes, sha256 `438019a5...6b88a65a`, curl-verified (200, size, PK).

What changed: the rider in `assets/bikes/gully_100.glb` was one pale grey mannequin. Its materials
`Cloth_Jersey`, `Cloth_Jeans`, `Gloves`, `Boots` had linear albedo around 0.35-0.51, which renders as
light blue-grey. `_collect_glb_materials()` now routes those four through `_rider_look()`: maroon jacket,
dark denim jeans, near-black boots and gloves. Blue helmet untouched.

Lesson (important): `_build_rider()` in `bike_model.gd` is only the FALLBACK when a bike has no .glb.
`_try_glb()` takes over for `gully_100`, so editing `_build_rider()` changed nothing in game - two renders
looked identical and a pure-red test also looked identical, which is how the dead path was found.
To change the real rider, change the glb surface materials (linear albedo), not the fallback builder.

Evidence: build/q_bikeSideH.png (after) vs build/q_bikeSideE.png (before, pale grey),
build/q_bikeRearG.png (rear, after). All 480x270, camera 1.9/1.15/40.3 -> 0/0.95/40 and 0.9/1.2/42.2 -> 0/0.8/39.8.

Not verified: nothing on a real phone. The rider look was only checked in the offscreen renderer.

# Indian Bike Simulator 3D - status 26 Dec 2026, 01:39 IST

## Where this project came from
Recovered from the 22 Dec signed armv7 APK (Godot RE tools, full project recovery).
APK: https://huggingface.co/datasets/husainilibrary/husaini-library-books/resolve/main/bike-sim-builds/ibs3d-0.1.0-armv7.apk
(37,148,048 bytes, sha256 40a1d98c0244..., lib/armeabi-v7a only)

## Toolchain on this box (workspace)
- Godot 4.8: /workspace/tc/Godot_v4.8-stable_linux.x86_64
- Blender 4.2.3: /workspace/tc/blender-4.2.3-linux-x64/blender
- GDRE tools: /workspace/tc/gdre/gdre_tools.x86_64
- Rendering: xvfb-run + LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe, --rendering-driver opengl3

## Done 26 Dec
- Bike + rider rebuilt in Blender (blender/bike_gen.py) -> assets/bikes/gully_100.glb.
  Node contract used by scripts/vehicles/bike_model.gd: Steer, Wheel_Front, Wheel_Rear,
  Rider, HeadlampLens, Tail; materials Paint_*, Lamp_*, Tail_*.
  After replacing a GLB you MUST run: godot --headless --path . --import
- Chase camera closer (3.15 m / 1.40 m), far chase 5.6 m.
- HUD: speedometer 190 px, moved to bottom-centre-left; fuel/condition/nitro to left column.
- First-person camera bug fixed: rider hidden for modes 2-4.
- Traffic verified spawning and visible (auto-rickshaw, truck seen in frames).

## Next (in order)
1. Rider model: back/shoulders shaping, knee spheres visible from behind ("eyes"), neck gap.
2. Bike paint: clear coat / specular; per-class variants from bike_gen.py.
3. Lighting: sun energy + exposure are blowing buildings to white; add colour grading (quality preset Ultra).
4. Zone detail: village emptiness, ghat terrain/road blending.
5. Rebuild Android toolchain (export templates, build-tools, JDK) and ship armv7 APK; test numbers on a 3 GB phone.

## 26 Dec 02:40 - GLB was never being used (root cause found)
`BikeModel.create()` called `_build()` (procedural crude bike) and NEVER called `_try_glb()`.
So every in-game bike, rider and helmet was the old procedural placeholder - that is why the
Blender asset looked good in Blender/GLB preview but the game showed a red bar / tan strip
(the procedural tail light and the procedural neck). The GLB path was dead code.

Fixes:
- create() -> _setup_params() then `if not _try_glb(): _build()`.
- split numeric params out of _build() into _setup_params() so both paths share them.
- _pivot_at/_node_aabb no longer use global_transform (bike is not in the tree at create
  time, so global transforms returned identity); they now accumulate local transforms
  from the node up to the GLB root (_rel_xform).
- set_paint() now also sets metallic 0.35 / roughness 0.30 / specular 0.5, and _try_glb()
  applies paint_color at the end (before, GLB paint materials kept whatever was exported).

Verified with renders: build/bike_cam0.png (chase), build/bike_cam6.png (side),
build/q_city_city.png. Blue helmet, blue body panels, tail light + number plate present.

Still open (visible in these shots):
- side view: a pink/red curved piece near the front fork and a flat panel under the bike -
  needs identifying (could be a stray part in bike_gen.py or the road dash behind).
- buildings are flat white, no texture (step 2 of the order).
- HUD: city name text overlaps the minimap; FUEL/CONDITION/NITRO bars run under it;
  right-side buttons overlap the MAP/G+/G- column.
- rider jacket reads pale/washed under the current lighting.

## 26 Dec 02:48 - step 2 first pass: building colour + facade texture, lighting down
- InstanceBatcher.add_scene(scene, xform, scale_mul, facade, force_facade): when a facade
  material is passed it replaces the mesh material (buildings pass force=true).
- world_builder._make_facades(): 8 facade materials, each a 64x64 procedural ImageTexture
  (4 windows across, 3 floors, sill + floor band) on a tint (cream, sand, terracotta,
  pink, teal, grey, mustard, off-white), triplanar uv1_scale 0.125 (1 tile per 8 m),
  mipmapped. Buildings stay batched in MultiMesh, so this costs no extra draw calls.
- _place_model() takes an optional facade; city / village / industrial building calls pass
  _facade_for(i) so tints vary per building.
- Lighting: sun 0.95 -> 0.82, ambient 0.30 -> 0.24, tonemap exposure 0.92 -> 0.78.
- Clip recorded from this build: 13.7 s, max 58.6 km/h, /downloads/ibs3d_ride_v3.mp4

Still open:
- near buildings still washed out; facade tile is too large on tall buildings (window
  pattern should scale with height, or uv1_scale per building size).
- village is empty around the spawn point.
- HUD overlaps (city name over minimap, bars under minimap, right buttons over MAP/G+/G-).
- side view: unidentified pink curved piece near the front fork.
- not tested on a phone; no APK built (export templates missing in this box).

## 26 Dec 02:50 - HUD correction + right column label fix
- CORRECTION to my own earlier note: the city name / fuel bars do NOT overlap the minimap.
  Code check: minimap y 22..198, info VBox starts at 206, bars at 300. My earlier line was wrong.
- The real HUD problem: the right utility column labels (LIGHT etc.) were wider than their
  27 px circles and ran off the right screen edge. Fixed in touch_controls.gd:
  util column centre w-44 -> w-52, util label font 20 -> 15 (steer/throttle circles unchanged).
- Verified in build/q_city_city.png: all 8 utility labels now sit inside their circles.

## 26 Dec 03:32 - bike asset repaired (wheels were at the world origin), village infill
Root cause of the "pink curved piece" and the odd side view: in bike_gen.py the wheel parts
are authored in local space and parented with `matrix_parent_inverse = parent.matrix_world.inverted()`,
which KEEPS the world transform - so every tyre/rim/hub/spoke stayed at the world origin in the
middle of the bike. The fenders were authored at absolute coordinates, so they floated over
nothing. Fixed: wheel parts now parent with Matrix.Identity(4) (local space), after join too.
Also: front/rear fender arcs rebuilt from 26/24 overlapping segments (were 13/15 with gaps, they
looked like teeth), rim radius WHEEL_R - tyre_half*2.9 and rim 0.042 thick so more rubber shows.
Verified: /workspace/ibs/out/glb_side_check3.png (Blender render of the exported GLB) and
build/bike_cam6.png (in game).

Paint fix: _collect_glb_materials() ran AFTER the Steer node was reparented out of the GLB root,
so the front fender (Steer_mesh surf 5, Paint_Body) was never collected and kept the exported red.
It is now collected before any reparenting. All four Paint_* surfaces report the paint colour.

First person (camera mode 2) verified: eye-level, mirrors + handlebar at the bottom, no helmet
blocking the view. Camera mode 3 shows no bike at all (camera in front of the model) - open bug.

HUD: stat labels (FUEL / CONDITION / NITRO) had no minimum height and sat on top of their bars;
they now have a 21 px min height with 4 px separation.

Village: the spawn point (-700, 300) is inside the lane loop, which was an empty field. Added
_village_infill(): 18 houses placed inside the loop with 16 m clearance from the lane, 20 m from
the spawn and 17 m from each other, plus 6 trees. Verified: build/q_village_village.png.

Still open: village ground is bare grass (needs dirt paths, fences, fields), camera mode 3 empty,
a translucent teal shape visible in camera mode 5 near the road, near buildings still washed out,
no phone test, no APK (export templates not installed).

## 26 Dec 04:17 - ground grass texture + building facades (colour and window grid)
Ground: the ground mesh already had world-space UVs (uv = world * 0.05). A 64x64 tiling grass
tile (FastNoiseLite: two octaves of green, a few dry patches, darker blade streaks) is applied
with uv1_scale 3 -> one tile about every 6.7 m. NO triplanar: the triplanar version stalled the
software renderer past 2 minutes and would cost fillrate on a 3 GB phone. Before: flat #3d5a33.
Facades: window grid went from 4x3 to 6x4 per 64 px tile and uv1_scale 0.125 -> 0.2 (tile about
5 m), so a window is about 0.8 m instead of 2 m. Tints deepened from near-white creams to
sand / terracotta / ochre / teal-grey / rose / olive / mustard / stone. Window frame is now light
(sill #efe9dd) on a dark glass, so it reads at distance.
Known remaining: mipmap smear shows as light streaks at the top edges of tall buildings, and
nearest buildings still look a little flat. Software renders now take about 80-100 s per zone
(llvmpipe, not a game cost).

## 26 Dec 04:24 - objective pill fixed, village map POIs, facade smear diagnosed
Pill: it was the objective banner (hud.gd) - a fixed 460 px black slab that showed the single
word "Free roam" when no mission was running, which is what the parent saw as an empty black box.
Now it sits in a centred HBoxContainer and sizes to its own text, background alpha 0.82 -> 0.66,
and the free-roam line reads "FREE ROAM . MAP se mission chuno".
Village map: world_builder now collects village_pois (each infill house, the pond, the spawn) and
world.gd appends them to WorldLayout.pois() before hud.setup, so the village minimap is no longer
an empty polygon. NOT yet verified in a village render.
Facade smear: cause is triplanar blending - buildings placed at 45 degrees blend the X and Z
projections and the texture smears down the wall; thin roof trims stretch too. Tried plain top and
bottom rows plus uv1_triplanar_sharpness 14 - it looked WORSE, reverted. Next attempt: turn
triplanar off and use the models' own UVs (one tile per face).

## 26 Dec 04:57 - facade smear FIXED (triplanar off), village minimap verified
Facade materials no longer use triplanar: uv1_triplanar = false, uv1_scale 1 (the models' own
UVs, roughly one tile per face). The 45-degree blend smear is gone and the windows read cleanly.
Remaining: thin roof/trim surfaces still get a squashed tile, so a few buildings show a dark or
blue-grey band at the top edge.
Village minimap verified in build/q_vmap_village.png: lane loop plus 18 house dots, the spawn
marker (orange) and the pond are drawn.
New: scripts/tools/shot4.gd + scenes/shot4.tscn - one-shot village render, because shot2 always
renders the city first and the bash timeout cut the village.
Spotted in the village shot, not fixed: a large palm sits right in front of the spawn camera and
clips the view; a dark blurred blob sits in the sky (weather cloud layer); a purple bicycle prop
lies at an odd angle near the spawn.

## 26 Dec 05:03 - Android toolchain rebuilt, armv7 APK 0.2.0 exported
Toolchain (all under ~/.local/share/godot, outside the 1 GB /workspace budget):
export_templates/4.8.stable (from Godot_v4.8-stable_export_templates.tpz), java-sdk-17
(Temurin 17.0.21.1), android-sdk (cmdline-tools 11076708 + platform-tools + build-tools 34.0.0
and 36.1.0 + platforms android-34 and android-36), keystores/debug.keystore (generated with
keytool, storepass android, alias androiddebugkey). editor_settings-4.8.tres already pointed at
those three paths, so nothing else was needed.
export_presets.cfg: Android, armeabi-v7a only, arm64/x86 off, use_gradle_build=false,
package com.zamastudio.indianbikesimulator3d, versionName 0.2.0, code 2.
Build: godot --headless --path . --export-debug "Android" /tmp/ibs3d.apk -> 47,236,662 bytes,
signed by build-tools 36.1.0 apksigner. aapt2: native-code 'armeabi-v7a' only, targetSdk 36,
renderer gl_compatibility (project.godot). sha256
0481277765fc23ad262a007af412c636078598695e93f692456e3a5a13879036. Copy at
/downloads/ibs3d-0.2.0-armv7.apk. NOT installed or run on a phone yet.
Delivery is open: google-drive upload refuses files over 26,214,400 bytes and the github tool has
no file or release upload, so the 46 MB APK needs a host that takes it.

## 26 Dec 05:09 - delivery blocked, village palm fix in, render not finished
APK 0.2.0 is built and sits at /downloads/ibs3d-0.2.0-armv7.apk (47,236,662 bytes, sha256
0481277765fc23ad262a007af412c636078598695e93f692456e3a5a13879036). It cannot be delivered
tonight: every upload tool I have refuses more than 25 MiB (Drive 26,214,400 bytes, cloud browser
upload-file 25 MiB), the github tool has no file/release upload, and a public host (catbox) is
blocked because the owner never chose that host. Plan for the morning: SSH deploy key
(~/.ssh/ibs3d_deploy, public key ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIRvfBBSAAhkDZem4OOTwYjwO8rIzdrsx9rqGm6DrFxi
ibs3d-build-push) added to a repo with write access, then push the APK to bike-sim-builds/ and
test the raw link with curl (200, content-length 47236662, first two bytes PK).
Game fix in this run: _build_scatter now skips trees within 55 m of the village spawn (-700, 300)
and anywhere inside the village box x -840..-560, z 195..410 - a palm was landing right in front
of the spawn camera. The verification render (shot4, village) did not finish inside 110 s this
time, so the fix is coded but NOT yet seen on screen.
The dark smudge in the sky is not weather (weather.gd has no cloud geometry): it is the objective
pill's own soft shadow - a crop of q_vmap_village.png shows it hugging the panel's lower edge.
Still open: purple bicycle prop lying at an angle near the spawn, thin roof trims taking the
facade texture (dark/blue band at the top of some buildings).

## 26 Dec 05:11 - APK 0.2.0 pushed to GitHub, link verified
Repo github.com/mohammadzama111/zama-builds (public), branch main, folder ibs3d/, via the SSH
deploy key ibs3d-build-push (pushed with `git push <url> main`; the sandbox refuses `git remote
add`). Link:
https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.2.0-armv7.apk
Verified with curl: 200, content-length 47236662, first two bytes PK, full download sha256
0481277765fc23ad262a007af412c636078598695e93f692456e3a5a13879036 = local file. Still NOT installed
or run on a phone. Future builds go to the same repo, one folder per app.

## 26 Dec 05:47 - palm in front of spawn gone, sky blob found and fixed
Scatter trees are now excluded within 55 m of the village spawn (-700, 300) and inside the village
box; verified in build/q_palm4_village.png (the spawn view is clear).
The dark blob in the sky was NOT weather and NOT the HUD: a HUD-hidden render still showed it. It
was the procedural sky drawing a second sun disc for the "Moon" DirectionalLight3D that day_night.gd
creates (light energy 0 by day, but the disc still draws, dark). day_night.gd now sets
moon.sky_mode = SKY_MODE_LIGHT_ONLY and world_builder's "SkyFill" light does the same. Verified in
build/q_blob1_village.png - clean sky.
Render tip for this box: quality 3 at 1280x720 takes over 110 s (timeouts), quality 1 at 800x450
takes about 25 s. shot4.gd now takes a third arg "nohud" to hide the HUD for diagnosis.

## 26 Dec 05:53 - v0.2.1 built and pushed
Second light sky disc fix verified with a controlled A/B from one build: HUD on and HUD off both
show a clean sky (build/q_ab_hud_village.png, build/q_ab_nohud_village.png). The earlier
inconsistency was my own doing - I had compared a pre-fix shot with a post-fix shot.
The facade "skip flat surfaces" heuristic in instance_batcher.gd was tried and reverted: it put a
dark band across the middle of the buildings. The right fix is to identify the wall mesh per model.
v0.2.1: 48,737,277 bytes, sha256 5e864c148f4bdc95756c310f30f3ee9dd7fdde78ab5b73605de19bb224b1658a,
versionCode 3, armeabi-v7a, signed. Pushed to github.com/mohammadzama111/zama-builds (ibs3d/,
BUILD.md updated). Raw link verified: 200, content-length 48737277, full download sha256 matches.
Still not installed on a phone.

## 26 Dec 06:32 - traffic visible, APK slimmed, v0.2.2 pushed
Traffic: _spawn_vehicles now samples every circuit's full loop and places the first 7 vehicles on
points that are 28-170 m from the player, inside his forward cone (dot > 0.55), at least 14 m
apart. The earlier attempt only sampled the first 220 m of each loop, which on these big loops
never reached the player, so it placed nothing. Verified in build/q_traffic3_city.png and by a
headless print ("TRAFFIC_SPAWN picks=7").
APK size: every build was carrying the project's build/ screenshots. export_presets.cfg now has
exclude_filter="build/*,docs/*,*.md"; the APK went from 50,993,572 to 38,329,103 bytes.
v0.2.2 (versionCode 4) pushed to zama-builds, raw link verified: 200, content-length 38329103,
sha256 ea1e72040e5bc462c956ab94967a2194540d2867efd439b19b7cbde5dedeaad4. Not installed on a phone.
Tried and reverted: turning off the forced facade made the buildings lose their colour, so force
stays on and the dark band on the plinth/trim surfaces is still there.
New tools: scenes/shot5.tscn (free camera still: quality tag px py pz tx ty tz), scenes/dbg5.tscn
(prints 3D nodes near a point with mesh info).

## 26 Dec 06:36 - village denser, facade limited to the biggest mesh, v0.2.3 pushed
_village_infill now places 24 houses in a 26-72 m ring around the spawn (15 m apart, scale 7.5 m)
instead of 18 spread over the whole loop; the six infill trees skip the spawn's forward view and
sit at 34 m. instance_batcher.add_scene picks the biggest mesh of a building (_biggest_mesh) and
only that one takes the facade, so plinths and roof trims keep their own material.
v0.2.3: 38,329,103 bytes, sha256 31acc193f9280080622a5b7e9b0a1a7243a572c953fc0df5c60bf94042aad298,
versionCode 5. Pushed to zama-builds and verified over curl (200, same content-length, full-download
sha256 matches). Repo now holds 0.2.0 through 0.2.3; the owner only needs 0.2.3.
Still not installed on a phone - the owner has to test.

## 26 Dec 06:39 - camera mode 4 fixed, v0.2.4 pushed silently
The "purple bicycle" near the spawn is not a prop bug: a pixel scan of the old village shot found
it at (858,350) and a crop shows a mini-character (dark head, striped purple/blue body) standing
on the road - a pedestrian, seen small. No traffic vehicle is purple either (colours are white,
navy, maroon, green, cream, dark; trucks orange).
Camera mode 4 "Handlebar" was sitting inside the front bodywork, so a flat panel filled the lower
screen. It now sits at (0, 1.12, -0.30) looking at (0, 0.92, -8): handlebar in frame, view clear.
v0.2.4 (versionCode 6, sha256 35f2f369c2b4de2ac19f364bf37edd007d0add3377633c6a785b000de42604c3)
pushed to zama-builds and verified over curl. Parent's new rule: no per-build messages to main -
push silently, one daily summary, give the newest verified versionCode only when asked.

## 26 Dec 07:15 - road footpaths + kerbs (v0.2.5, versionCode 7)

- `_pavement()` now raises each city block's footpath to 0.16 m with a kerb ring (`mat_kerb`).
- New `_road_footpath()` in `world_builder.gd`: for `city`, `ring` and `industrial` roads, a vertical
  kerb face (0.17 m) plus a 1.5 m walkable strip at the road edge, `mat_footpath` top. Previously the
  road just ended in flat asphalt-coloured ground.
- Verified by render `build/q_kerbside3.png` (free camera at the spawn road, low angle): the strip reads
  as a footpath between the edge line and the grass on both sides.
- APK 0.2.5 = 38,329,103 bytes, sha256 ea38b21e..., pushed to zama-builds and curl-verified (200, PK,
  sha256 match). Not yet run on a phone.

## 26 Dec 07:20 - handlebar detail + camera 4 eye line (v0.2.6, versionCode 8)

- `_add_bar_detail()` in `bike_model.gd`: rubber grips, chrome bar ends, brake levers, mirror stalks and
  mirror heads, built in bike-local space and re-parented onto the steer pivot so they turn with the bars.
  Guarded for the `nopivot` path.
- Camera mode 4 moved to `origin + b*Vector3(0, 1.30, -0.06)` looking at `(0, 0.86, -8)`: rider's eye
  line just behind the bars. Before this the camera was 14 cm from the bars and the mirror stalks filled
  the screen as giant tubes.
- Verified: `build/bike_cam4.png` (bars + mirrors frame the road, tank hump in the middle),
  `build/bike_cam0.png` (chase close, no stray parts), `build/bike_cam3.png` (helmet view clean).
- APK 0.2.6 = 38,333,199 bytes, sha256 84328bf3..., pushed and curl-verified (200, PK, sha256 match).
  Not yet run on a phone.

## 26 Dec 07:20 - the dark band on building plinths / floor trim

- Kenney `city-commercial/building-*.glb` carry a single material (`colormap`) with the floor slabs and
  plinth painted into the texture. The same navy band appears on cream, pink and green buildings, so it
  is not our facade tint multiplying anything - it is the model's own art. Left as is.

## 26 Dec 07:26 - mountain terrain was invisible from above (winding bug)

- `_build_mountain()` built its grid triangles in the wrong winding order, so every face was culled when
  seen from above. From an aerial camera the whole zone read as a flat white/grey plane with the road
  floating on it; only the road ribbon and the props were visible.
- Fixed by reversing the triangle order to `[[p00, p11, p10], [p00, p01, p11]]`. Proven with the same
  build: `build/q_mtnfree2.png` (aerial, terrain + road + delineator posts + rocks now render) against
  `build/q_mtnfree.png` (before, empty plane).
- OPEN: the gameplay view at the road midpoint (`build/q_mtn2_mountain.png`) still reads flat - a pale
  green plane on the left, a large grey plane on the right, no visible slope or props. The terrain grid
  is coarse (25 x 29 m cells) and the road only sits 0.25 m above `mountain_height()`, so the camera
  behind the bike can end up inside the slope. Next run: raise the road corridor above the grid (or
  flatten the grid along the road), then re-shoot.
- City render from the same build (`build/q_mtn2_city.png`) is unchanged by the winding fix.

## 26 Dec 07:32 - ghat zone: what was tried, what stands (v0.2.8, versionCode 10)

- Terrain grid triangles are wound so the faces point down; from above the whole zone was culled and the
  ghat read as an empty pale plane. Reversing the winding (`[[p00, p11, p10], [p00, p01, p11]]`) plus
  `cull_mode = CULL_DISABLED` makes the terrain solid from every angle - proven with the same build:
  `build/q_mtnair3.png` vs the reversed-winding aerial that shows ground, slope, road, posts and rocks.
- Tried a flattened 24 m shelf under the road corridor so the coarse grid would follow the road. Reverted:
  on a switchback the nearest road segment in plan view is often the leg above or below, so the shelf
  jumped a level and buried the road (ray at the road midpoint hit MountainBody above the road surface).
- OPEN: the gameplay view at the road midpoint (`build/q_mtn6_mountain.png`) still reads flat - pale green
  ground plane on the left, a uniform cream plane on the right, no visible slope shading or roadside
  props. The aerial view is fine, so this is about how the slope is lit and framed at eye level, not about
  the mesh being missing. Next run should test: camera position on the slope, terrain vertex colours at
  eye level, and whether fog is washing the slope out.

## 26 Dec 08:05 - ghat zone detail (v0.2.9, versionCode 11)

- `mountain_height()` in `world_layout.gd` got two finer octaves (`fold` 6.5 m, `grain` 1.6 m, both scaled
  by the same `s` falloff), so the ghat is no longer one smooth ramp. The road follows the same function,
  so it stays glued to the terrain.
- Terrain vertex colours were authored in sRGB but used by the shader as linear, which rendered the whole
  slope about twice as bright and read as flat cream. Now `c.srgb_to_linear()`. Same-build proof:
  `build/q_mtn7_mountain.png` (brown-grey slope) against `build/q_mtn6_mountain.png` (cream plane).
- New `_ghat_rock_cut()`: a continuous, smoothed rock cut face on the uphill side of the ghat road, with a
  trimesh collider so the bike cannot ride through it. Proof: `build/q_ghatroad4.png` from a free camera at
  the road midpoint (-140, 120.6, -1530).
- `_build_mountain_props()`: delineator posts and the parapet now go on whichever side of the road actually
  falls away, instead of always on the same side.
- City render from the same build (`build/q_mtn11_city.png`) is unchanged: no regression.
- Still open: from the chase camera the ghat still looks hazy. Fog density (0.0018) is the next thing to
  test there, in one build with fog on/off.
- APK 0.2.9 = 38,342,105 bytes, sha256 b77f840d..., pushed and curl-verified (200, PK, sha256 match).
  Not yet run on a phone.

## 26 Dec 08:07 - fog test on the ghat (reverted, not the cause)

- Medium preset fog_density 0.0019 -> 0.0010 and re-shot the ghat chase view (`build/q_fog1_mountain.png`):
  almost no change against `build/q_mtn11_mountain.png`. So the hazy look is not the fog; the pale green
  half of the frame is the valley floor (the ground plane) seen from 118 m up, which is correct for a ghat.
  Reverted, no global fog change shipped.
- What the ghat actually still lacks is props that sell the height: trees below the road edge, a guardrail
  with visible posts on the valley side, and something to look at on the uphill side in the chase framing.

## 26 Dec 08:12 - v0.3.0 (versionCode 12) pushed

- Fog colour test first: `#aebdc9` -> `#8fa4b8` (world_builder + day_night day target). Aerial A/B at the
  ghat (`build/q_tvaer2.png` vs `build/q_tvfog3.png`) shows distant ridges separating from the sky instead
  of going white. City re-shot (`build/q_fogc2_city.png`) - no regression, sky/haze slightly bluer.
  Note for the record: the "white blob" in the high aerial is mostly fog at 1-2 km distance, not a terrain
  bug; at gameplay distance the slope reads brown correctly.
- Valley side of the ghat road now carries rocks and scrub (rock_largeA/C, rock_smallA, plant_bushLarge,
  3 per sample, 9-33 m out, sat on `mountain_height`), so the drop has depth instead of bare terrain.
  First attempt used `tree_pineTallA.glb`, which does not exist in the Kenney nature kit - `_place_model`
  silently returns on a missing scene, so nothing was placed. Checked the asset folder and switched to rocks.
- Build: 38,342,105 bytes, sha256 a2c2eb81f51409af2ca467f86ef2778a31a526d280d7fea642fb837e09d393b2,
  armeabi-v7a only, versionCode 12 verified with aapt2. Pushed and curl-verified (200, content-length match,
  sha256 match, PK header). Not tested on a phone yet.
- Next: highway signage and leftover zone detail, then bike feel (accel/brake/nitro, camera shake, engine sound).

## 26 Dec 08:15 - v0.3.1 (versionCode 13) pushed: zone boards + km stones

- `_zone_board(pos, yaw, text)` in `world_builder.gd`: green panel 6.0 x 1.6 m on two concrete posts,
  white strip on top, `Label3D` with the zone name in 3D (font 64, pixel_size 0.0112), plus a StaticBody3D
  so you can hit it. Placed at the start of the highway `(17.8, 0, 452)` yaw 180 "NH-44 HIGHWAY" and
  before the ghat `(-17.8, 0, -884)` yaw 0 "GHAT MOUNTAINS". Note: the ghat is at z < -950, NOT at the
  north end of the highway - the first placement at z=1372 was wrong and was moved.
- `_km_marker(pos, yaw)`: white 0.92 m stone with a black cap, every 200 m from z=500 to 1380 on the
  northbound left shoulder (x=+17.2, India drives on the left).
- Verified by render: `build/q_bd3.png` (NH-44 board, text legible, not mirrored), `build/q_bd4.png`
  (GHAT MOUNTAINS board with the ghat behind it), `build/q_bd5.png` (km stone on the shoulder).
- Build check: versionCode 13 + versionName 0.3.1 via aapt2, pck sha differs from 0.3.0 (proves the
  export picked up the new scripts; the APK byte count repeats across builds because the sparse pck is
  padded to a fixed size, so size is not a change signal - compare pck sha instead).
- Pushed, curl-verified: 200, content-length 38342105, sha256
  d11729b98c8d168c86cdbdd58ec6bc558ae93c66d5624553d9ba542a3dbaef56, PK header. Not tested on a phone.
- Still open on the highway: no bus shelter / rest-stop signage, and the industrial estate has no entry
  board (its access road placement was not confirmed, so it was left alone rather than guessed).

## 26 Dec 08:45 - v0.3.2 (versionCode 14) pushed: bus shelters + industrial board

- `_bus_shelter(pos, yaw)` in `world_builder.gd`: back wall + two side walls (4.0 x 2.3), metal roof
  4.6 x 2.8, bench with two legs, 5.6 x 3.4 concrete apron, dark fascia board with a yellow "BUS STOP"
  Label3D on the front edge, plus a StaticBody3D. Open side is local +Z, so the caller yaws it at the road:
  northbound `(18.6, 0, 640)` yaw -90, southbound `(-18.6, 0, -560)` yaw +90.
- First pass had the sign floating above the roof and the shelter sitting straight on grass; both fixed
  and re-rendered (`build/q_sh2.png` before, `build/q_sh3.png` / `build/q_sh4.png` after).
- `INDUSTRIAL ESTATE` entry board at `(455, 0, 169)` yaw -90, on the verge of the Industrial Spur
  (spur runs (420,180) -> (520,180) -> (620,190), width 13). Verified by render `build/q_ib1.png`.
- Build: 38,346,201 bytes, sha256 cb8af6220b3011d11e16d020a24cf10c57ac14bf149be31de0064db174441079,
  versionCode 14 via aapt2, pck sha differs from 0.3.1. Pushed, curl-verified (200, length + sha match, PK).
  Not tested on a phone.
- Next: bike feel (accel/brake/nitro curve, camera shake, engine sound), then village gate area.

## 26 Dec 08:52 - v0.3.3 (versionCode 15) pushed: engine curve / top speed / nitro

- Built a measuring harness, `scenes/dbg8.tscn` + `scripts/tools/dbg8.gd`: loads the real world, puts the
  bike on NH-44 at z=470, drives it through `world.hud.touch` (the same path the HUD uses), and prints
  0-30 / 0-60 / 0-100 times, top speed after 30 s, gear shifts, and a brake run from 80 km/h.
  Run it headless: `godot --headless --path . scenes/dbg8.tscn` (~80 s wall clock).
- BEFORE (v0.3.2 physics): 0-30 1.72 s, 0-60 9.90 s, never reaches 100, top 68.5 km/h, shifts +2@0.9s
  +3@3.7s +4@18.1s. Nitro made no difference at all.
- Cause: `drive = power_force * in_throttle * (0.35 + 0.65 * headroom)` cut engine force as speed rose,
  on top of the drag term, so the bike could never reach its own `top_speed` (92 km/h for Gully 100).
  Nitro appeared dead only because the HUD overwrites `in_nitro` from `touch.nitro` every frame - the
  physics was fine; my first test was setting `bike.in_nitro` directly.
- Fix in `scripts/physics/bike.gd`: `DRAG_AREA` 0.55 -> 0.48 and engine force is now
  `power_force * in_throttle * bite`, where `bite = clampf(v / 8.0, 0.55, 1.0)` is a crawl-speed torque
  limit. No high-speed power penalty; drag alone sets the top end and the `max_speed` clamp holds it.
- AFTER (same build, same harness): 0-30 1.88 s, 0-60 6.10 s, top 91.0 km/h, shifts +2@1.1s +3@3.3s
  +4@7.7s. Brake from 80 km/h: 2.30 s / 25.8 m. Nitro: 0-60 2.30 s, top 96.6 km/h.
- This changes every bike proportionally (they all gain their stated top speed).
- Build: 38,350,654 bytes, sha256 9903d3b6f62ddb6e4c68759a6ddf6d7a62e303b9698863d4f92f77ebc703f362,
  versionCode 15 via aapt2. Pushed, curl-verified (200, length + sha match, PK). Not tested on a phone.
- Next: camera shake at speed / on impact, engine sound tied to rpm, then village gate area.

## 26 Dec 09:32 - v0.3.4 (versionCode 16) pushed: crash impact camera shake

- Checked first: engine sound already follows rpm (`_update_audio` in bike.gd: pitch 0.62-1.87 from rpm,
  volume from throttle, wind volume from speed, skid loop under braking) - nothing to add there.
- Missing was impact: `crashed` only produced a HUD toast, so hitting a wall had no camera reaction.
  Added `add_impact(strength)` to `bike_camera.gd` (`_impact = maxf(_impact, clampf(strength / 8.0, 0, 1))`,
  decays at 1.6/s, adds `_impact * 0.3 * shake_amount` to the jitter) and wired `_on_crash` in world.gd.
- Harness `scenes/dbg9.tscn` + `scripts/tools/dbg9.gd`: ray-fans 16 directions from the bike to find a real
  wall, drives into it, and samples camera jitter before / just after / during the decay. Note: sample by
  wall clock, not frames - headless process frames run far faster than 60 Hz and frame counting hides the
  decay. Also `yaw = atan2(away.x, away.z)` to face the wall (the negated form drives away from it).
- Measured: 0.0059 m at rest, 0.212 m right after a real crash (condition 100 -> 82.6), back to baseline
  within about half a second. Scales with the Camera shake slider, so 0 disables it.
- Build: 38,355,107 bytes, sha256 3c27a545ac2fe9a9eb3a282bb1fe584e7ff882e97e47b255fdf4298506da3289,
  versionCode 16 via aapt2. Pushed, curl-verified (200, length + sha match, PK). Not tested on a phone.
- Next: village gate area, rest-stop signage, and a first look at what the debug scenes add to the APK
  (scenes/dbg*.tscn and scripts/tools/* still ship inside the build).

## 26 Dec 09:34 - v0.3.5 (versionCode 17) pushed: REST STOP board

- `_zone_board(Vector3(-15.2, 0, 1104), 180, "REST STOP")` in `_build_highway_props`: the rest area at
  (-26, 0, 1150) was a bare canopy with no sign. Placed at z=1104, not 1120, because a highway lamp
  already sits at z=1120 on that verge. Verified by render `build/q_rs1.png` (board legible, canopy behind).
- Build: 38,355,107 bytes, sha256 40a9d892484a6a1e4a7e6cdf7e81a808aee7996a5e7a4b48f58dd1e8a60c686b,
  versionCode 17 via aapt2. Pushed, curl-verified (200, length + sha match, PK). Not tested on a phone.
- Next: village gate area, then decide about excluding the debug scenes from the export.

## 26 Dec 10:17 - v0.3.6 (versionCode 18) pushed: village gate + linear surface colours

- Village gate was at (-548, 0, 268) with no rotation - 90 m north of the village road, so nobody drove
  through it. Village road passes (-520,170) -> (-620,215); at x=-548 that is z=182.6. Gate moved there,
  yaw 114.2 deg so it spans the carriageway, and `_village_gate` gained a yaw parameter plus a
  "RAMPUR VILLAGE" Label3D on the lintel. Verified `build/q_vg1.png`, `build/q_vg2.png`.
- While checking the gate the village road rendered pure white. Cause: `_mat()` and `_emissive()` assign
  an sRGB hex straight to `albedo_color`/`emission`, which the engine reads as linear, so every surface we
  build ourselves was about twice as bright. Now `c.srgb_to_linear()`. Same class of bug as the terrain
  vertex colours fixed in 0.2.9. Grass (texture) and Kenney buildings (own materials) are unaffected.
  A/B: `build/q_vg2.png` (white road) vs `build/q_vg3.png` (asphalt), plus `q_lin1_city/village/mountain`.
  Caveat: shot2's framing differed between the two city renders, so the city A/B is not a strict
  same-camera pair - the village and ghat pairs are.
- Build: 38,355,107 bytes, sha256 fbc782ba0596c86a46f0274978018d7fabb71bddedea4f1ec08fcd5ff3ff0128,
  versionCode 18 via aapt2. Pushed, curl-verified (200, length + sha match, PK). Not tested on a phone.
- Worth a second look next run: with surfaces now correct, re-check the ghat rock cut and the kerb/footpath
  contrast - both were tuned against the over-bright materials.

## 26 Dec 10:22 - v0.3.7 (versionCode 19) pushed: bike headlight at night

- Added an optional hour argument to `shot2.gd` (`-- <quality> <tag> <hour>`) so night can be rendered:
  `q_night1_*` at 21:02 showed the city as near-black silhouettes with no usable light ahead of the bike.
- Found the cause: `bike_model.gd` builds a `SpotLight3D` headlight but sets `light_energy = 0.0` and
  nothing ever turned it on, so the bike had no headlight at any hour. Street lamps also only have an
  emissive head mesh, no actual light - that is why the night street is lit by nothing.
- Fix: `bike.set_headlight(on)` sets the spot to 3.2 energy, and `world._physics_process` calls it with
  `clock.hours < 6.5 or clock.hours > 18.5`. Verified `build/q_night2_city.png` - the road ahead of the
  bike is lit at 21:02; daytime is unaffected because the light is off between 06:30 and 18:30.
- Build: 38,355,107 bytes, sha256 c3328eae405309b857582264f0c7c7c34fdf32c7ecf608cc2b217a42353154e6,
  versionCode 19 via aapt2. Pushed, curl-verified (200, length + sha match, PK). Not tested on a phone.
- Night is still the weakest time of day: no street lighting and no lit windows. Next candidate is
  OmniLight3D pools under the highway and city lamps, budgeted by the quality preset's `lights` value.

## 26 Dec 11:03 - v0.3.8 (versionCode 20) pushed: one headlight state

- 0.3.7 set `headlight_spot.light_energy` from the clock every physics frame, which would have undone the
  HUD's LIGHT button (`bike.model.set_lights`) on the next frame. Fixed properly:
  `bike.set_lights(on, manual)` owns the state, `bike.auto_lights(night)` only applies while
  `lights_manual` is false, `world._physics_process` calls it with the clock, and the HUD button calls
  `set_lights(..., true)`. `bike_model.set_lights` still drives the lamp, tail and lens emission.
- Checked headless (`scenes/dbg10.tscn`): 21:00 energy 4.00 lights_on true manual false; rider turns them
  off -> energy 0.00 after 90 frames; noon -> 0.00.
- Tried a stronger lamp (energy 8, range 75) and reverted it: the night stills (`q_night3` vs `q_night4`)
  had different traffic and framing, so I could not show the stronger beam was actually better. Not shipped.
- Build: 38,359,564 bytes, sha256 fda98b88a145494d85c2ffb9cc527d389886e0a5ea3b89ab45f36b57d5539366,
  versionCode 20 via aapt2. Pushed, curl-verified (200, length + sha match, PK). Not tested on a phone.
- Open: night streets are unlit (lamps have no light source). Next run: give lamps real light with a
  small pool of OmniLight3D reassigned to the nearest lamps, budgeted by the quality preset, and verify
  with a FIXED camera night A/B (add an hour argument to shot5 so the same viewpoint can be compared).

## 26 Dec 11:06 - v0.3.9 (versionCode 21) pushed: street lamps light the street at night

- `_place_lamp` now records each lamp head in `builder.lamp_spots`. `world._build_street_lights()` makes a
  pool of `min(quality.lights, 8)` OmniLight3D (range 17, energy 2.8, #ffd9a0, no shadows), and
  `_update_street_lights()` re-picks the lamps nearest the bike every 0.4 s within a 220 m window,
  turning them all off in daylight. One light per post would be far too many for a 3 GB phone.
- Added an optional hour argument to `shot5.gd` (`-- <q> <tag> px py pz tx ty tz <hour>`) so night can be
  A/B'd from an identical viewpoint - shot2's framing shifts between runs and is not a valid A/B.
- Evidence: `build/q_nightA.png` (no street lights) vs `build/q_nightB.png` (pool, 120 m window) vs
  `build/q_nightC.png` (220 m window, energy 2.8). Walls, verge and kerb beside the nearest lamps are lit.
- Build: 38,359,564 bytes, sha256 75494cbbb85e1540b3064bd25b130a08c92c4c87e7b9cfa34686435a6e60cf21,
  versionCode 21 via aapt2. Pushed, curl-verified (200, length + sha match, PK). Not tested on a phone.
- Open risk: 8 dynamic lights is unverified on real hardware. If the phone stutters at night, lower the
  cap in `world.gd::_build_street_lights` first (that is the one number that controls the cost).

## 26 Dec 11:48 - night checks on highway and ghat (no build, verification only)

- `shot5.gd` gained two optional args: `<hour>` (8th) and a "place the bike here" flag (9th). Without the
  bike at the location a night shot proves nothing, because the street-light pool follows the bike, not
  the camera - the first highway night shot looked unlit for exactly that reason. The bike is placed at
  `WorldLayout.mountain_height(x, z) + 0.7` so it also works on the ghat (y=0.7 put it 118 m under the road).
- Highway night (`build/q_hwnight2.png`): the lamp on the verge now throws a warm pool onto the grass and
  the road edge, toll plaza lit - street lighting is visibly working where the rider is.
- Ghat night (`build/q_ghnight3.png`): dark, as it should be - no lamps on a mountain pass, only markings,
  parapet posts and a few rocks catching light. Not proven unrideable, but the headlight reach (55 m) is
  the thing to raise if the owner says the ghat is too dark at night.
- Daylight kerb check after the linear colour fix (`build/q_kerbday.png`): kerb/footpath strip reads clearly
  against the asphalt and the grass verge, so nothing needs re-tuning there.
- No build shipped from this entry; the only changed files are dev helpers (`shot5.gd`).

## 26 Dec 11:52 - lit windows attempt: FAILED and reverted, nothing shipped

- Tried to make the facades glow only in their windows at night: built a second 64x64 emission image next
  to the albedo tile (windows warm/dark pattern, everything else black) and set
  `emission_texture` + `emission_energy_multiplier = 1.1` at night on every `_facade_mats` entry.
- Result `build/q_winnight.png`: the whole facade went blazing white, not just the windows - so the
  emission texture was not masking anything (either it was not sampled per-UV as expected, or the
  material fell back to plain white emission). Reverted both edits; `build/q_reverted.png` is back to the
  0.3.9 night look. Nothing was built or pushed from this attempt.
- If this is picked up again: check `emission_texture` binding first (keep an explicit reference to the
  ImageTexture, try `texture_filter` and mipmaps matching the albedo tile), and A/B a single building
  before touching all eight facade materials. The revert also broke `var m: = StandardMaterial3D.new()`
  for one render (parse error, caught immediately) - the fix was restoring that line, so diff the file
  carefully after any scripted cut.
- Live build is still v0.3.9 / versionCode 21.

## 26 Dec 12:52 - night visibility pass + village lamps: v0.4.0 and v0.4.1 pushed

- 0.4.0 (versionCode 22): night was near-black. Raised night sky ambient 0.06 -> 0.11, moon light cap
  0.32 -> 0.42, street-lamp omni energy 2.8 -> 4.2 and range 17 m -> 21 m. Daytime values untouched
  (ambient still lerps to 0.34 at full day, sun unchanged). A/B on one build, same camera, 21:00:
  build/q_n_cityB.png (before, road pure black) vs build/q_n_cityC.png (after, road reads grey, bus
  shelter and grass visible, wider lamp pools). Live link verified.
- 0.4.1 (versionCode 23): the village had no lamp posts at all, so at 21:00 it was a black field.
  Added one lamp per village house, placed 8 m toward the village centre so it lands on the lane side
  (`_build_village`, right after `_compound_wall`). `lamp_spots` went 57 -> 69 and dbg12 confirms the
  pool lights 8 of them with the bike parked in the village.
- Render build/q_n_vil5.png (800x450, 21:00, bike in the village): houses, temple and road now read at
  night; the lamp pools are still faint at that distance - worth one closer look before calling the
  village night done. NOT claimed as finished.
- Camera lesson for future village shots: village ground is y=0. `Vector3(-548, 0, 182.6)` is the gate
  at z=182.6, not a height. A village camera sits at y ~ 9, not 182 - three renders were wasted
  looking at empty sky because of that misread.
- New dev helpers: scenes/dbg11.tscn (terrain/height dump), scenes/dbg12.tscn (street-light pool check,
  prints how many omni lights are on and where).

## 26 Dec 13:20 - night verification done (village, lamp pool, ghat)

- build/q_n_vil6.png (21:00, camera 6 m up at (-770,250) looking at the village): houses, compound
  walls, a truck on the lane and the grass all read now. Before 0.4.0 this frame was black.
- build/q_n_pool.png (standing under a village lamp at (-744,197)): the ground under the lamp is
  clearly brighter than the surrounding grass, so the pool does light the lane - it is a soft, wide
  pool, not a hard cone, because the omni has range 21 and energy 4.2 with no shadows.
- build/q_n_ghat2.png (21:00 at the ghat, bike present): hills, road edge, guard rails and rocks read
  by moonlight. The ghat has no lamps on purpose; this is the intended look, not a bug.
- So the night pass is verified for the three places the player actually drives: city, village, ghat.
  Nothing about it has been seen on a phone yet.

## 26 Dec 14:12 - camera mode 3 (Helmet) fixed, v0.4.2 pushed

- The old Helmet mode sat at local (0, 1.92, -0.02) looking forward, so it showed no part of the bike
  and read as a floating camera. It now uses the Rider cockpit framing (0, 1.75, 0.55) looking at
  (0, 1.70, -8) - bars and both mirrors in the lower frame - with fov 5 degrees tighter and a soft
  visor vignette.
- The vignette is a generated 256x144 RGBA radial image on a CanvasLayer at layer 0, so it sits over
  the 3D view and under the HUD (HUD is CanvasLayer 1). At layer 3 it dimmed the minimap and the
  touch buttons, which is why it moved.
- Verified by render, same bike, same spot, same build: build/q_helm2.png (Rider) vs q_helm3e.png
  (Helmet). Both show the cockpit; Helmet is visibly tighter and edged by the visor.
- Bug found on the way: `_visor.visible` was only set inside `_apply_rider_visibility()`, which runs
  from `_apply_immediate()` and not on a plain `set_mode()`. It is now also set at the end of
  `_process` - dbg14 prints visor visible=true in mode 3.
- New dev helper: scenes/dbg14.tscn (visor state check).
- Live: v0.4.2, versionCode 24, 38,373,296 bytes, sha256
  e81719e693d91f366e943ff8f9dbe882008d174dbfc39951996f640032d6c081, link curl-verified.

## 26 Dec 15:03 - lit windows at night, v0.4.3 pushed

- What failed twice: `emission_texture` on the facade material. With an emission map the whole facade
  rendered solid white (q_winnight.png, q_win_night.png), so the map is not masking on this renderer -
  emission fell back to plain white. Reverted again, and the two attempts are now recorded so nobody
  repeats them.
- What works: real window quads. `_make_windows()` builds one QuadMesh 0.95 x 1.15 m plus a single
  material (dark glass by day, emission #ffcf8a at 1.5 energy by night). `_add_windows()` places them on
  all four faces of every building that takes a facade: rows every 3.6 m from y=2.4, columns every
  3.2 m, about 30 percent skipped by a position hash so it is not a grid of LEDs. They go through the
  existing batcher, so they cost one mesh + one material group.
- The walls swap to a second albedo tile at night (`set_night_facades`, tile darkened 30 percent with
  warm panes painted in) - the day texture is kept in the material meta so the swap is reversible.
- Toggled from `world._update_facade_emission()` only when the day/night state actually flips, because
  emission_enabled is a material feature toggle.
- Verified by render: build/q_win_night4.png (21:00, dark blocks full of warm windows) and
  q_win_day4.png (11:00, same buildings, windows read as dark panes, no white-out).
- Note for the next run: shot5 with `bikehere` in daylight hangs past 100 s in the software renderer
  (shadows + the bike in frame). Day renders are fast WITHOUT bikehere (5 s), night renders are fast
  WITH it. Use that split.
- Live: v0.4.3, versionCode 25, 38,377,753 bytes, sha256
  5d10418051981d42464b0a65970c46d35aa23d43af7d6ccffa8ab68f938d52ad, link curl-verified.

## 26 Dec 15:36 - lit windows checked in the village too

- build/q_vilnight7.png (21:00, village): the houses show warm lit windows as well - the window quads
  come from `_place_model`, so every building that takes a facade gets them, city and village alike.
- build/q_vilday.png (11:00, same camera, no bike): village reads normally in daylight, no stray
  floating panes.
- build/q_stnight.png (21:00, on the highway at z=620): no buildings in that frame, so it proves
  nothing about windows - the city block render (q_win_night4.png) stays the evidence for the road view.
- Disk: the /tmp/zb* git clones from each push were piling up (about 10 GB); cleaned out, workspace
  box back to 19 GB used of 30.

## 26 Dec 16:25 - street view of the windows, roof trim verdict, version control

- build/q_citynight2.png (21:00, camera 4 m up on the spawn street looking north): buildings on both
  sides with warm lit windows, a truck ahead, lane markings readable. This is the view that matters -
  the earlier window check was a static block close-up, not the road.
- Roof trim verdict: build/q_rooftrim.png (11:00, close on three building tops) shows a dark navy cap
  along the roof edge. That is the model's OWN trim material, not the facade texture stretched over it
  (the batcher only hands the facade to the biggest mesh, and the trim keeps its own material). It
  reads as a roof parapet, so it is NOT a bug and is being left alone.
- Tried and reverted in the same hour: an adaptive street-light pool that measures fps and gives lights
  back below 24 fps. It cannot be judged from here (this box renders in software at a few fps, so the
  tuner fires in every render and changes what the screenshot shows). Left out rather than shipping
  behaviour nobody can verify; the deterministic cap of 8 stays. Revisit when the owner reports real
  frame rates from the phone.
- Version control finally exists: `git --git-dir=/workspace/ibs3d-git --work-tree=/workspace/ibs3d`.
  The git dir is deliberately OUTSIDE the project so it cannot end up inside the APK. First commit
  951c357 is the v0.4.3 state, working tree clean. Every later change should be committed here so a
  build can be diffed and rolled back instead of trusted from memory.
- Live build is still v0.4.3 (versionCode 25) and matches the source in the tree.

## 17:20 IST - 0.4.4 (versionCode 26): nature palette, missing assets, ghat cover

Found while looking at the ghat in daylight: it was a bare grey slope. Three causes, all fixed in one build.

1. **Kit material colours are pastel.** Every leaf surface in `assets/kenney/nature` carries albedo (0.45, 0.93, 0.87) - it renders turquoise - and every rock and trunk carries (0.95, 0.74, 0.62) - it renders salmon. `InstanceBatcher._nature_swap()` now matches those two source colours by value and returns palette materials (`#4f7a33` / `#648c3f` leaves, `#86796a` stone) set up in `WorldBuilder._prepare_nature_tints()`. Matching on colour, not on material instance id, is what works: an id map registered from a separately instantiated copy of the scene never matched the copy the batcher collected.
2. **Four of five scatter tree paths and both ghat pine paths named assets the kit never shipped** (`tree_default`, `tree_detailed`, `tree_oak`, `tree_thin`, `tree_pineTallA`, `tree_pineSmallA`). `_place_model` returned silently, so they were never placed. Replaced with the four palm variants that do exist plus boulders and brush. `_place_model` now `push_warning`s once per missing path.
3. **Ghat detail.** Grass tufts (`grass_large`, 1.6-2.8 m) on both shoulders every 4 m, brush every 8 m, boulder outcrops uphill (`rock_largeC`, not `cliff_rock` - that one is a 1 x 1 x 0.17 slab and scaled up it reads as a standing board). Mountain terrain colour ramp moved to `smoothstep(0.30, 0.86, h)` so the road at ~118 m runs through scrub and earth instead of past the end of the green ramp.

Renders: `build/q_ghatday.png` (before) vs `q_ghatday9.png` (after), `q_villageLane2.png` (village palms now green/brown).

Note: `world.gd` builds the world step by step and never calls `WorldBuilder.build()`; anything added to `build()` is dead code. `_prepare_nature_tints()` had to be called from `world.gd` right after `_make_materials()`.

APK: 38,391,124 bytes, sha256 d59fdb995cbba6b04f319ec09259d9fc3e1d1f012eb3c3fa10c1448da80afe1b, pushed and curl-verified (HTTP 200, PK header, sha match). Not installed on any phone yet.

Next: owner phone-test defects first when they arrive. Otherwise city block interiors and the industrial estate are the two zones still thin on detail.

## 17:56 IST - 0.4.5 (versionCode 27): city streets, day window quads

- City blocks: palms along both pavements (~150 trees, uniform height 5.5-8 m) and shop awnings over the ground floor of every commercial building. Streets were a grey road between bare walls.
- Night glow quads were visible in daylight as black squares: they sit 7 cm off the wall and do not line up with the windows painted into the facade texture. `world.gd` now finds the window batch after `_batcher.flush()` and stores it as `builder.win_batch`; `set_night_facades()` toggles its visibility. Night verified unchanged (q_citynight5.png still shows the lit grid).
- `_place_model_uniform(path, pos, yaw, height)` added: `_place_model` scales by footprint, so a palm (0.17 m across) became a 30 m tree with a 4 m trunk on the pavement. Trees and poles must use the uniform helper. Village square palm fixed with it too.

Renders: q_citystreet2.png (oversized trunk), q_citystreet3.png (correct palms), q_citystreet4.png (day, no black squares), q_citynight5.png (night still lit).

APK: 38,395,220 bytes, sha256 c6669dbbdcec342f1d8dbd214542ac4809943cdacb0462e32aa581351cfa4958, pushed and curl-verified.

Open: awnings are placed on the block-street side of each building, so half the buildings show them only from the other street - check from a ride before tuning. Industrial estate still has no detail pass (its blocks are pavements + two big sheds each).

## 18:42 IST - 0.4.6 (versionCode 28): industrial estate yards

- Each industrial plot (160 x 160, four of them at x 627/807, z 67/247) was a bare concrete apron with two sheds. `_industrial_yard()` now adds: fenced perimeter (posts every 5 m, three rails), seven shipping containers in five colours with some stacked, ten drums by the sheds, a hedge along the inside of the fence, and two yard lamps per plot.
- Cost: fence one mesh, one mesh per container colour, one mesh for drums, hedges through the batcher. About seven extra draw calls per plot.
- Renders: q_indA.png (before, empty apron), q_indC.png (fence and drums from the road), q_indYard2.png (containers, hedge, factory behind).

REPO NOTE: `zama-builds` is shared with another app (husaini-library pushed 1.4 at 18:41 while this build was cloning), so a push can be rejected as non-fast-forward. Clone fresh, copy the APK, prepend BUILD.md, commit and push in the same clone; never assume the clone you made a minute ago is at head. Only touch `ibs3d/`.

APK: 38,395,220 bytes, sha256 7e70154956c3cdbf13b99e502f43e686d94c268b42d3592e5023677e7275c523, pushed and curl-verified.

### 0.4.6 verification (from the APK itself, not the preset)

- `aapt2 dump badging`: package `com.zamastudio.indianbikesimulator3d`, versionCode 28, versionName 0.4.6, `native-code: 'armeabi-v7a'` only. So the artifact on the phone is the armv7 build the owner needs, not a universal/64-bit one.
- Headless world build (`scenes/world.tscn`, 75 s) finishes with no SCRIPT ERROR and no "missing model" warning. The only warnings are Godot's scene-owner notices from the bike model (Steer/Wheel pivots), which are harmless.
- `scenes/tests.tscn` is broken: it references `res://tests/test_runner.gd`, which does not exist. Pre-existing, not from today. Either restore the runner or delete the scene; the shot/dbg harnesses are the real tests right now.

## 19:28 IST - 0.4.7 (versionCode 29): village courtyards and lanes

- The village was houses on raw grass. Each of the 12 houses now gets a swept dirt courtyard in front and a lane from that courtyard toward the village centre. All of it is one merged mesh (`VillageGround`) with `cull_mode = CULL_DISABLED`: the lane quads are built from a direction vector, so their winding flips with direction and half of them disappeared when culled (the first render showed pads on only some houses).
- Village palms (house trees and the 18 scatter palms) switched to `_place_model_uniform`, so trunks are the right thickness.

Renders: q_vilA.png (before), q_vilTop2.png (top-down, pads and lanes visible), q_vilD.png (after, from the lane).

APK: 38,399,316 bytes, sha256 6fcb459db64a011bc349763e199b33e7022047f2214d1bfd1c750385de03b740, versionCode 29, armv7 only (aapt2), pushed and curl-verified.

## 20:11 IST - 0.4.8 (versionCode 30): highway verges

`_highway_verge()` in `world_builder.gd`, called at the end of `_build_highway_props()`.

- **Before (q_hwyToll.png):** tarmac stopped dead on grass. 24 m of road, then a flat green plane on both sides. Looked like a test track, not a highway.
- **After (q_hwyToll2.png):** gravel shoulder 2.6 m each side, white edge posts every 30 m, and a tree line (palms + brush) set 9-22 m back with random height/rotation. Same camera, same build, one variable.

Implementation: shoulders as a single ArrayMesh ribbon built along the road direction (CULL_DISABLED, same lesson as the ground quads), posts as one batched box mesh, trees via `_place_model_uniform` so the 0.17 m palm model is not scaled by footprint into a 30 m tree. Covers NH-44 (z 420..1420) and NH-7 (z -420..-980).

Artifact: `ibs3d-0.4.8-armv7.apk`, 38,399,316 bytes, sha256 `96d6d463dd1bd480823313a568cfb409dfbcb4283de3773f432a26dbd21cc45e`. aapt2 on the shipped file: versionCode 30, native-code armeabi-v7a only. curl on the raw URL: HTTP 200, size match, sha match, first bytes "PK".

Still not tested on any phone. That is the parent's loop, not mine.

## 20:24 IST - ghat hairpin lamps: placed, NOT verified, nothing shipped

- `_build_mountain_props()` now places a lamp on the inside of every bend sharper than 9 deg (8 m sampling), on the valley side at 5.6 m, plus one at the viewpoint. 95 lamp spots total now (was ~83), and the street-light pool picks the nearest ones to the bike, so no extra runtime lights.
- First attempt put them on the uphill side at 6.6 m: that is behind the 5.4 m rock cut, so the heads glowed and the road stayed black (`build/q_ghatlampA.png` vs `q_ghatlampB.png`, same build, lamp block toggled with a one-token `if true:`). Moved to the valley side.
- Proof the lamps are wired correctly (`build/q_ghatlampC.png` + printed light dump): 2 lamp spots 9.5 m and 12.9 m from the bike at the (330,-1290) hairpin, both holding an OmniLight3D with energy 4.2, visible, at head height 6.9 m. So the geometry, the spot list and the pool all work.
- What is still unproven: whether the resulting pool of light is actually visible on the ghat tarmac at night. The night renders so far framed into the dark slope and read as black. No build was made from this change.
- Next cycle: render a rider-height chase view along the road (camera 2.2 m above the road, 12 m behind the bike, looking along the next 40 m), then judge the pool. If it still reads black, raise the pool energy for the mountain only, or add an emissive pool decal under the head instead of relying on the omni falloff.
- Dev harness: `shot5.gd` now prints the nearest lamp spots and the live light positions when an 11th arg is passed.

## 21:02 IST - 0.4.9 (versionCode 31): ghat hairpin lamps

- `_build_mountain_props()` now puts a lamp on the valley side of every bend sharper than 9 deg (8 m sampling) plus one at the viewpoint: 95 lamp spots total. The street-light pool only ever holds the 8 nearest to the bike, so this adds no runtime lights.
- Each hairpin lamp also gets `_lamp_pool()`: an unshaded warm disc laid on the tarmac, rim vertices sampled on `mountain_height` so it follows the grade instead of clipping it. Hidden in daylight through `set_night_facades()`.
- Two things the renders caught, both fixed: lamps on the uphill side at 6.6 m sat behind the 5.4 m rock cut (heads glowed, road black); and the pool disc has to be night-only or it reads as a painted circle in daylight (`build/q_ghatday11.png`).
- A/B, same camera, same build, only the lamp block toggled with a one-token `if true:`: `build/q_ghatfixB.png` (no hairpin lamps - black blue void) vs `build/q_ghatfixA2.png` (lamp post, warm head, road corridor and grass readable, distant heads down the pass).
- Earlier attempts in this cycle failed on framing, not on code: I had replicated `mountain_height` with the wrong `MOUNTAIN_START_Z` (-980 instead of -950), so the cameras sat 7-9 m under the road and every shot was the inside of the hillside. Fixed by reading the constant.
- Honest limit: the ghat is still a dark pass at night - the lamps mark the bends, they do not floodlight the hill. The pool discs are subtle at rider height; whether they are strong enough on a real screen is unverified.
- Artifact: 38,403,412 bytes, sha256 5b6dc64c7816aba6f45c1e3c2608f2ad66a02993a73a092d990e9b4881369b77, versionCode 31, armeabi-v7a only (aapt2 on the downloaded APK). curl: 200, size+sha match, PK. Not tested on a phone.

## 21:08 IST - traffic visibility check, and a real defect found (nothing shipped)

- Rider-height render of the city street (`build/q_trafCity.png`) and the highway (`build/q_trafHwy.png`, which also shows the 0.4.8 verge working: gravel shoulder, edge posts, palms). Traffic is present and moving in both zones - truck, cars, bike - so "traffic must show" is not broken.
- **Defect:** a truck seen from behind reads as a hollow frame. The cargo box shows its top and bottom panels from inside and you can see the road and the lane dashes straight through it, so the two end faces are not drawing. Enlarged crop: `build/crop_truck.png`.
- Tried the obvious fix: `cull_mode = CULL_DISABLED` on the traffic body and glass materials. Re-rendered the same camera (`build/q_trafCity2.png`, `crop_truck2`): **still hollow**, so it is not back-face culling. The faces are genuinely missing or degenerate, or the vehicle is not drawing the mesh I think it is.
- Next cycle: reproduce with a fixed camera and one forced truck (dbg scene, no random traffic), inspect `MeshBuilder.box` output for the truck's dimensions (2.4 x 1.86 x 7.5 at y 1.26) and check whether `quad()` for the +-Z faces produces zero-area triangles at that size. Do not ship a guess.

## 21:09 IST - hollow truck: isolated test says the mesh is fine (no build)

- Built `scenes/truckdbg.tscn` + `scripts/tools/truckdbg.gd`: one forced `TrafficVehicle("truck")` on a plain ground plane, three cameras (side, rear, front), no world scene.
- Result: the truck is **solid from all three angles** (`build/q_truckside.png`, `q_truckrear.png`, `q_truckfront.png`). Body box, cab box, wheels all present. So `MeshBuilder.box` and `traffic_vehicle.gd::_build_body()` are not the cause.
- That contradicts the world render (`build/q_trafCity.png` crop), where the same kind of truck (orange = truck palette `#c97a2b`) shows its interior and the road through the back. Same mesh, different result, so the difference is in the world scene's render state, not the geometry.
- The `cull_mode = CULL_DISABLED` change on the vehicle materials is in the tree and did not change the world result. It is harmless (vehicles are closed boxes) but it is not the fix, and it has not been shipped.
- Next cycle: print the traffic vehicles near the city camera (kind, position, child names, per-mesh visible/aabb) from a `shot5` run with the dbg arg, and find out what is actually being drawn there. Do not ship a guess, and do not touch the truck geometry until the object is identified.

## 21:13 IST - 0.4.10 (versionCode 32): the "hollow truck" was a market stall in the road

- Correction to the 21:08 entry: there is no hollow-truck defect. An isolated render of a `TrafficVehicle("truck")` from side, rear and front is solid, and a vehicle dump from the city camera showed the nearest vehicles were a car at 4.8 m and a bike at 16 m - no truck anywhere near. The orange frame was `_stall()`.
- Real bug: `_build_city()` placed 8 market stalls on a ring of radius 46 m around the origin. Four of those angles land on the x=0 / z=0 carriageways, so a stall stood in the middle of the lane (stall = orange roof, 4 thin posts, counter, open sides - which is exactly what a hollow box looks like from behind).
- Fix: stalls are placed per block now, on the raised footpath, 2.2 m in from the block edge, at most one per block, turned to face the street. The ring is gone.
- A/B from the same camera (spawn road, looking north): `build/q_trafCity.png` (stall in the lane) vs `build/q_citystall.png` (lane clear, traffic further down the road).
- Also reverted the `CULL_DISABLED` experiment on the traffic materials: the mesh was never the problem, and back-face culling on vehicles is worth keeping on a 3 GB phone.
- Artifact: 38,407,881 bytes, sha256 75b4d205a66194722b2a40ae2457ad2ad63d67a8b896ac779dd7f5ecbb788941, versionCode 32, armeabi-v7a only. curl: 200, size+sha match, PK. Not tested on a phone.

## 21:56 IST - 0.4.11 (versionCode 33): junction direction boards

- `_city_junction_boards()` at the end of `_build_city()`: a green 4.2 x 1.0 board on two posts at 3.0 m, on the footpath (x offset 9.3 m) 34 m before each of the nine signalised crossings, facing the approach. Names cycle through CITY CENTRE / AKBARPUR RD / STATION RD / SADAR BAZAR / BUS STAND / OLD CHOWK / MANDI / CIVIL LINES / RING ROAD. Each has a collision box so the bike cannot ride through it.
- A/B, same camera (spawn road, 0/2.4/320 looking at the verge): `build/q_juncBf.png` (bare verge) vs `build/q_juncAf2.png` (board with "OLD CHOWK" legible at 45 m).
- Written but NOT shipped: `_hazard_board()` and its loop over the four ring-road corners. The corner shot (392,392 looking at 424,424) did not finish inside 70 s, so there is no visual proof; the loop is parked behind an empty `for` with a comment saying why. Do not enable it until that render exists.
- Render flakiness seen this cycle: three shots timed out at 55-100 s while three leftover Godot processes from earlier killed runs were still on the box, then the same shots finished in 20-30 s. Not a code problem - kill stale processes before concluding something hangs.
- Artifact: 38,407,881 bytes, sha256 81764461230cbe02a84b5e425e1876d7d549b771e060e43908afaeab6a1ebb62, versionCode 33, armeabi-v7a only. curl: 200, size+sha match, PK. Not tested on a phone.

## 22:01 IST - 0.4.12 (versionCode 34): ring-corner hazard boards

- `_hazard_board()` enabled at the four ring-road corners: three boards per corner (white panel 2.6 x 0.9 with three black bars, two posts), on the outside of the turn, facing inward at the approach.
- Why 0.4.11 shipped without them: the corner shot kept timing out at 70-80 s. Cause was the software renderer at 1280x720 looking across the whole city, not the code. At `--resolution 640x360` the same shot finishes in 27 s (`build/q_ringCorner4.png`: three boards standing on the grass outside the corner, faces toward the camera). `q_ringCorner3.png` is the same camera with the loop still parked - empty corner.
- Artifact: 38,407,881 bytes, sha256 6326b717ee8d003349628892887b1f2b1dbd9c57abd1d977f970905928204efa, versionCode 34, armeabi-v7a only. curl: 200, size+sha match, PK. Not tested on a phone.

## 23:36 IST - 0.4.13 (vc35): ghat daytime chevrons

- 18 white chevron boards, one on the outside of every hairpin bend on the ghat road, each on two
  posts, with black chevron bars on the face. The ghat only had lamps at the bends until now, and a
  lamp is invisible in daylight.
- Verified: the build log lists all 18 board positions, and a daytime shot of the first bend
  (q_ghatChev5.png) shows the board and its posts standing on the road edge.
- NOT verified: the chevron bars themselves at rider height, and no build has run on a phone.
- APK 38,411,977 bytes, sha256 1abfed69ca391795b65ea5f33e284fbd044d12cc80a4855ca4233267fc1a4613.
- Kitchen gardens: shelved. Three different build approaches each produced geometry that was in the
  tree with a correct bounding box and never appeared in a frame, while a plain debug box in the same
  frame drew fine. Not worth another cycle until the render harness is proven with a standalone test.

## 00:08 IST (27 Dec) - 0.4.14 (vc36): chevron boards fixed

- Root cause of the 0.4.13 boards looking like white strips on the grass: they were placed on the
  UPHILL side of each bend (the cut side), where the rock cut is higher than the road, so each board
  was buried and only its top edge showed. Moved to the valley side and grounded with
  mountain_height, so the posts stand on the ground.
- Board grown to 4.0 x 1.6 m with three 38 cm chevrons (0.4.13 had 15 cm bars on a 3.2 x 1.2 board,
  which read as a plain white slab at 20 m).
- Verified: daytime shot 28 m up the road from the first bend (q_chevFinal.png, crop_chev.png) shows
  the board standing on its post with the dark chevrons on the face.
- NOT verified: rider height at 12 m (those cameras timed out repeatedly on llvmpipe), and no build
  has ever run on a phone.
- APK 38,411,977 bytes, sha256 26c30fc710b258e2c9b7ef4a55bc8dd3baa4b9623ffa84beb8a8fac6f3760f59.

## 00:14 IST (27 Dec) - 0.4.15 (vc37): real chevrons

- 0.4.14 drew each "chevron" as two bars crossing at the centre, which produced X marks. Now the two
  bars meet at a point, so each mark is a proper V, and the sign of the turn at each bend is
  computed (cross().y before prev_dir is overwritten) so the V points the way the road actually turns.
- Verified: rider-height shot 5.5 m in front of the first bend board, 480x270, three black chevrons
  on the white board pointing right, and the road does turn right there (q_chevProof4.png).
- Not verified: the other 17 boards individually, and no build has ever run on a phone.
- APK 38,411,977 bytes, sha256 f7a5a595f7e26424d663e311c964faba2bcb9691cac25176f4a4e47e9784c136.
- Camera lesson: shot5 treats ANY 9th user arg as "teleport the bike here", which put handlebars and
  the bike in the frame. Pass exactly 8 args (q tag px py pz tx ty tz) for a clean free camera.

## 00:17 IST (27 Dec) - 0.4.16 (vc38): city street furniture + off-white chevron boards

- Bus shelter on every third city block, on the pavement edge facing the road, and a bin at two
  corners of every block. The pavements were completely empty before.
- NOTE: a `_bus_shelter` already existed (used at two highway stops). The first attempt added a
  duplicate and the script failed to parse with "same name as a previously declared function", which
  is how it was found. The city now calls the existing builder.
- Chevron boards changed from mat_white to #d9d7cf: pure white was glaring in daylight.
- Verified: street-level shot down a city road shows shelters standing on both pavements
  (q_furn2.png); chevron board shot still shows three black chevrons on the lighter board
  (q_chevProof6.png).
- Not verified: bins do not read at that distance (0.5 m tall), and no build has run on a phone.
- APK 38,411,977 bytes, sha256 15499ec95807df8a950c95f36a88e2b2ea320cde74905e1324d3824eae650e28.

## 01:02 IST — 0.4.20 / versionCode 42 (live, curl-verified)
Owner ne 01:00 par do cheezein maangi thin: Cheetah par rider ka rang bike ke laal fairing se mil raha tha (pair laal block jaise, rider hawa me lagta tha), aur Sultan par rider poora kaala tha, kaali bike par ghul gaya tha.

Kya kiya:
- `_rider_palette()` — rider ke kapde ka rang ab bike ke paint se khud nikalta hai. `paint_color.get_luminance() < 0.16` (gehri bike) -> halka rider (jacket 0.34/0.26/0.17, jeans 0.16/0.19/0.26, helmet 0.62/0.63/0.66). Warna gehra rider (jacket 0.030/0.036/0.055, jeans 0.075/0.090/0.135, helmet = paint thoda gehra).
- Dono rider builders me wired: `_build_rider()` (fallback/parameter path, 7 bikes) aur `_build_posed_rider()` (glb path).
- `_build_rider` ka hip `_seat_h + 0.1` se `_seat_h + 0.02` — rider ab seat par baithta hai, uske upar tairta nahi.

A/B (side + gameplay rear, 480x270):
- q_k1Cheetah.png -> q_m1Cheetah.png / q_m1CheetahRear.png
- q_k1Sultan.png -> q_m1Sultan.png / q_m1SultanRear.png

Build: 38,420,328 bytes, armeabi-v7a only, vc42, sha256 26d9d55dc3781a927880074eafad4c6ccd73f0e95cf3ec54d84bc9ae1b7dbff4.
URL: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.20-armv7.apk
curl: HTTP 200, content-length match, first bytes PK, sha match. Phone par abhi tak nahi chala.

Naya standing rule (owner, 01:00): har build ke saath ek gameplay-camera (peeche se) shot bhi, sirf side view nahi.
NEXT: item 2 — light + shadow.

## 01:17 IST — 0.4.21 / versionCode 43 (live, curl-verified) — item 2 ka pehla hissa
Item 2 = light + shadow. Pehle naapa ki asli defect kya hai, phir theek kiya.

Naap (render + dbg, quality 1 = Medium):
- Din 17:20 par hi khatam ho raha tha: `daylight()` 18:00 par zero, aur 17:19 ke render me street raat jaisi thi.
- `rendering/limits/opengl/max_lights_per_object` = 8 (Compatibility renderer default). Street light pool bhi 8 tha, matlab road mesh par headlight ke liye jagah hi nahi bachi. Lamps ki energy 0 karke render liya to beam turant dikh gaya -> sabooot.
- Headlight ka SpotLight3D `HeadlampLens` node par tha jo bike ke origin (y=0.02) par baithta hai: beam zameen se shuru ho raha tha.
- Sheher ke lamp posts ke neeche koi pool nahi tha (sirf ghat par tha), isliye raat me post chamakte the aur tarmac kaala.
- Asphalt `#26292f` linear me itna gehra ki shadow usme ghul jaati thi.

Badla:
- `day_night.gd`: din 05:40-19:00 (`sin((hours-5.6)/13.2*PI)*1.55`), sun elevation bhi wahi span.
- `world_builder.gd`: asphalt `#3a4048`; `shadow_bias` 0.04 + `directional_shadow_blend_splits = true` + `fade_start 0.9`; naya `_add_lamp_pool()` — sheher ke har lamp ka pool ek hi merged mesh me (`CityLampPools`), `set_night_facades()` se raat me on.
- `world.gd`: street light pool 8 -> 6, taaki headlight 8-light limit me fit ho; `finish_lamp_pools()` build ke end me.
- `bike_model.gd` (glb path): headlight spot `(0, 0.86, -0.5)`, `rotation.x = -5` — lamp ki height par, thoda neeche.

Verify (480x270, isi build ke):
- q_s1eveRear.png (17:19 pehle, raat jaisa) vs q_t1eveRear.png (17:19 ab, din) — saaf farak.
- q_u1dayRear.png: road halki, shadow padhne layak.
- q_n3nofront.png: lamps off karke — headlight ka beam road par saaf.
- q_u1nightRear.png: raat ka gameplay view.

Jo ABHI verify nahi hua: lamps ON hone par raat me beam itna hi dikhta hai ya nahi (rear shot me beam saaf nahi dikha) — agla kaam. Bike ka apna contact shadow (blob) abhi nahi bana; dopahar me sun sar par hota hai to shadow bike ke neeche chhup jaati hai, isliye blob chahiye.
NEXT: contact shadow + night beam verify, phir item 3 (first-person camera).

## 01:35 IST — 0.4.22 / versionCode 44 (live, curl-verified)
- Contact shadow: `_build_contact_shadow()` — ek unshaded disc bike ke neeche, alpha 0.55 centre se 0 rim tak (vertex color alpha). Jagah model ke apne sabse neeche wale mesh point se nikalti hai (`global_transform * aabb`), isliye har bike par sahi baithta hai. Pehli koshish y=0.03 par thi aur bike ke andar chhup gayi — model ka origin wheel axle ki height par hota hai, zameen par nahi. Numeric A/B (IBS_NOBLOB=1 on/off, top camera): 916 pixels differ, max 99 — patch draw hota hai. Kaale tarmac par halka dikhta hai, grass/dirt aur raat me lamp ke neeche zyada.
- Raat ka beam ab verify hua: lamps ON (6) ke saath bhi headlight ka pool road par saaf (q_v1nightFront.png). 0.4.21 ka light-pool fix sahi hai.
- Soft shadow filter (project setting 0 -> 2) A/B kiya: 480x270 par farak maamuli, aur 3 GB phone par cost naapne ka koi tareeka nahi. Isliye 0 hi rakha, ship nahi kiya.
NEXT: item 3 — first-person camera.

## 01:42 IST — 0.4.23 / versionCode 45 (live) — contact shadow ab sach me dikhta hai
0.4.22 ka patch render hi nahi ho raha tha. Do wajah, dono pakdi gayi:
1. `vertex_color_use_as_albedo` ke saath unshaded material ne vertex colour (1,1,1,1) ko albedo maan liya — patch safed ban raha tha (pehle render me jo safed dhabba dikha tha wahi tha).
2. Patch ki jagah `global_transform * aabb` se nikalti thi, par `create()` ke andar model tree me hota hi nahi — identity milti hai, aur patch zameen ke neeche chala jata tha. Debug: material red + alpha 1 karke render liya -> kuch bhi nahi dikha.
Fix: teen alag discs (alpha 0.38 / 0.20 / 0.09, radius 0.34x0.86 / 0.46x1.02 / 0.60x1.18), centre z -0.30, fixed height 3.5 cm (dono builders model origin ko tarmac par rakhte hain: wheel bottom = 0). A/B `IBS_NOBLOB=1`: patch ke saath road par saaf dark ellipse, bina uske bilkul flat.
Note: 0.4.22 me jo "contact shadow" report hui thi wo galat thi — wo build me patch invisible tha. Ab 0.4.23 live hai.

## 0.4.27 (vc49) - 03:16 IST
Shipped: `ibs3d/ibs3d-0.4.27-armv7.apk`, 38,454,907 bytes,
sha256 `500b6a0699e9a3138092a9c39bb687e2378c3bb17fc25a8656e0b8ae3c77f091`, versionCode 49,
armeabi-v7a only (aapt2 dump badging), curl verified 200 + PK.

- Car/truck rebuilt: solid cabin + thin glass plate per face (left/right/front/rear). A glass *box*
  wider than the cabin was putting a dark slab on the roof, which is why every car read as an open
  pickup bed.
- Truck has its own shape now: chassis, tall cargo body behind, cab in front with windscreen.
- Wheels: tyre radius is big_r + small_r, so 0.3 + 0.11 hung 9 cm below the road and buried the
  body. Now 0.24 + 0.09 = 0.33 outer, sitting exactly on y = 0.
- Headlights at the nose corners (the side factor was applied twice, pulling both lamps to the
  middle), tail lamps red and separate material.
- Overlap bug: overflow vehicles spawned at a random distance with no spacing check (a truck and a
  bus were 2 cm apart). Placement now clears 12 m at spawn, 14 m on recycle, and the recycle spot
  uses the true arc length of the circuit point instead of idx/size*total_len.
- Follow gap 9 m -> 16 m, hard stop inside 8 m, so queues at a red light stop instead of piling in.
- New harnesses: `scenes/vshot.tscn` (one vehicle alone, plain background), `scenes/tcheck.tscn`
  (headless traffic audit).
- Audit, quality 1, 120 s ride at 12 m/s, 16 vehicles: 0 same-road overlaps, min same-road pair gap
  7.00 m, 0 wrong-lane/wrong-direction vehicles inside +/-7 m, ~9 vehicles within 150 m on average.
  Two samples flagged at lat 8.5 / 10.6 m: those are cars on a parallel road, not in our lane.
- Still not verified: never installed on a phone; night with 8 dynamic lights on 3 GB hardware.

## 0.4.28 (vc50) - 03:51 IST
Shipped: `ibs3d/ibs3d-0.4.28-armv7.apk`, 38,454,907 bytes,
sha256 `21a8749e3803afab6fba8d080ff0c92be25b8ad21cc6b3c914abbeff8fd84d16`, versionCode 50,
armeabi-v7a only, curl verified 200 + PK. (Same byte size as 0.4.27 is a zip-alignment
coincidence; hud.gdc inside is 7181 B vs 6650 B, so the new HUD code is really in there.)

- HUD left column: minimap + info panel + bars panel in one VBoxContainer, separation 12.
  Measured in-engine at 960x540, 1280x720, 1920x1080: MiniMap y 18..194, InfoPanel 206..321,
  BarsPanel 333..488, `gap_vs_prev=none` at all three. Text sits on dark rounded panels (alpha 0.88).
- Minimap disc centred on the left edge of its (stretched) box so it lines up with the panels.

### Zone survey for item 5 (renders q_z1city, q_z2toll, q_z3village, q_z4ghat)
- City centre: reads as a city, but ground floors are blank - no signboards, no awnings visible from
  the road, wide empty pavements.
- Village (Rampur, centre -780,320): weakest zone. Houses/huts/fields exist but the ground between
  them is bare flat green with one dirt path, so it reads as boxes on a lawn. Needs packed-earth
  lanes between houses, courtyard walls with gates, fields with crop rows, well/pond detail,
  hand pumps, buffalo/bullock carts, banyan/neem trees, haystacks.
- Highway/toll and ghats: to be judged next run from the same four-shot set.

## 0.4.29 (vc51) - 04:00 IST
Shipped: `ibs3d/ibs3d-0.4.29-armv7.apk`, 38,475,387 bytes,
sha256 `f102ff0f0de36cf0d1f8599417f09bcc1ff1bca6c9aca2d41cd6427638bf65b8`, versionCode 51,
armeabi-v7a only. Remote: HTTP 200, content-length exact match, first bytes 50 4b 03 04 (PK).

Village work (owner's item-5 order: ground -> poles -> walls -> skyline):
- `_village_lanes()`: every pad joins its 2 nearest neighbours + the chowk; chowk = 11 m packed
  earth circle. Lanes go into the existing VillageGround mesh (one draw call, CULL_DISABLED).
- `_village_ground_patches()`: 420 rotated quads, 6 greens close to the base grass, sizes 1.5-6 m,
  y 0.02-0.038 (offset per index to avoid z-fighting). One mesh, per-surface materials.
- `_field()`: soil base quad under the crop rows.
- `_village_power()`: 18 poles on 3 runs (gate run 9, west 5, north 4) at 28-30 m spacing,
  0.32 m square, 8.2 m tall, crossarm, 3 wires per span x 4 segments with 1.05 m sag.
  Wires only inside a run - the first version wired pts[] in order and cut diagonals across the village.
- `_compound_wall()`: 1.5 m walls all four sides, road side split into two 8.2 m halves with a
  2.2 m gate opening and two 1.9 m posts.
- `_village_screen()`: 33 m ridge (x -452..-340, z 10..720) + 94 trees on two rows + 58-tree belt
  across the north edge (z 124) with a gap at the main road.
- Measured: VILLAGE_POLES n=18, aabb x -929..-559, z 189..349.

Still open (not fixed, not claimed fixed): buildings at x ~ -520, z ~ 80 still show above the north
tree belt when looking NE from inside the village.

## 04:16 IST - 0.4.30 (versionCode 52) - village ground pass 2
Owner feedback (04:05): patch edges straight, lane edges hard, wall floating + gate gap, skyline still visible.

Shipped 0.4.30 / vc52, armv7, 38,479,483 bytes, sha256 197e04bf350be0d43d47fce4ef54a164aa608076f49df339c303ab5c65dc1a6e.

Changed (world_builder.gd):
- `_blob()` irregular 9-segment fan with tinted centre and white rim; `_village_ground_patches()` now lays 210 blobs (radius 5-17 m) with stronger tones. No straight patch edges remain.
- `_lane_soft()` brown core + 1.1 m skirt, variable width 1.25-2.1 m. Skirt colour must be pure white (1,1,1): a dark green here multiplied the shared grass texture into a hard dark band along every lane edge. Core tint #d9c6a4.
- explicit Vector3.UP normals on lane/patch quads + per-lane y offsets (0.004 m steps) - removed the saw-tooth z-fighting where lanes cross at the chowk. A faint sliver still shows on one lane edge in the NE shot.
- `_compound_wall()`: walls sunk to base y 0.72 with height 1.68; road side split into two 6.9 m halves at +/-4.25 meeting posts at +/-0.95; posts 2.14 m.
- north ridge: two spans (x -960..-566 and -530..-455) at z 74..134, 26-32 m tall, road gap kept.

Verified by eye (renders in build/): q_zg_vill (blob patches, soft lane edges), q_z30ne (ridge hides most blocks), q_z30rear / q_z30night / q_z30m3 / q_z30bar (gameplay shots).

Still open: building tops still poke above the ridge crest on the right of q_z30ne; compound wall base/gate not yet re-verified in a clean 0.4.30 shot (q_yz2house, pre-0.4.30, showed a floating segment at one edge).

## 04:30 IST - 0.4.31 (versionCode 53) - lane edge fade + ridge pass
Shipped 0.4.31 / vc53, armv7 only, 38,483,579 bytes, sha256 397185081020d372b0e5507be927e606df144fb281410f3f37ed1008b91cf44d
https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.31-armv7.apk

Changed this build:
- lane outer band now uses the ground's own textured material with world UVs and white vertex colour, so it IS the ground surface, not a coloured stripe; mid band narrowed to 0.35 m; core tone pulled slightly off orange. Verified in q_z39chowk, q_z39vill, q_z40chowk - the stair-step and the green/black stripe are both gone.
- chowk bands lifted 12 mm above the lane ends (the dashed rim in q_z38chowk is gone).
- north ridge rebuilt as a finer heightfield (9 m step) with more crest variation; compound wall thickened to 0.62 m with plinth + coping and gate halves meeting the posts (proof: q_z34w1, q_z34w2, q_z37gate).

Still open (honest):
- the ridge still renders as a flat pale mass: a plain colour reads pale under this sky, and vertex colours on the ground texture did not darken it. It needs its own noise/grass texture and a broken silhouette. In q_z40ne two building tops still show over the crest on the right.
- the courtyard pads in the village (dark trapezoids in q_z40chowk) still read as hard dark slabs.
- not installed or run on any phone; 8 dynamic night lights still unverified on 3 GB.

## 04:41 IST - 0.4.32 (versionCode 54) - mitti lanes, treeline, road z-fight
Shipped 0.4.32 / vc54, armv7 only, 38,483,579 bytes, sha256 77dd860298bdfa02604f56e4e866c680c0da503c824e89c3b91ff32f6801c8fe
https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.32-armv7.apk

Changed this build:
- lanes are kacchi mitti now: #8a6a4a core, two wheel ruts, a darker rim, then the ground's own textured grass band; neighbouring lanes alternate between two dirt tones so the whole village is not one brown. Verified in q_z49chowk, q_z49vill.
- the dark "floating slabs" near the chowk were NOT the aangan pads - a probe render with mat_dirt turned blue proved they are the dirt roads from WorldLayout. Fixed two things: dirt road colour matched to the lane brown, and the road ribbon lifted 2 cm off the ground plane, which removed the comb of stripes along every road edge (it was z-fighting with the ground mesh).
- aangan pads: the 7 cm box slabs are gone, replaced by round packed-earth patches with a grass fade.
- the pale 33 m ridge mesh is deleted. Four staggered rows of broadleaf trees (275 trees, trunk + 3 canopy blobs, 2 draw calls via MultiMesh) stand between village and city; the city towers no longer show over the village from the road (q_z49ne).
- sun raised to 54 deg and shadow_opacity 0.68 so the long hard shadows stop reading as slabs.

Still open:
- one tall city building still shows above the treeline at the far right in q_z49ne (x ~700-760).
- the treeline canopies are a flat grey-green at distance; they need a second tone and some size spread.
- village dirt roads still have a hard straight edge where they meet grass (roads, but wide).
- no build has ever been installed or run on a phone.

## 04:45 IST - 0.4.33 (versionCode 55) - dirt road skirt + treeline tones
Shipped 0.4.33 / vc55, armv7 only, 38,483,579 bytes, sha256 4003c9c70648e3b247e44516a7e6eae8551b4f0a92d7de98a298d47dfab4fa43
https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.33-armv7.apk

- village dirt roads from WorldLayout now get the lane treatment: a 2.4 m grass-material skirt ribbon at 4 mm, the road core sunk at 6 mm, and each road staggered 0.7 mm so overlapping ribbons stop z-fighting. Dirt tone lightened to #9a7a55 so a road is not the same brown as a lane. Verified q_z51chowk, q_z51vill.
- the comb artifact at the junction is much smaller (the mid band that drew the worst wedges is gone) but not gone.
- treeline: front rows deep green, back rows cooler blue-green, size spread 12-27 m, rows run to z 640. The last city block that showed at the far right of q_z49ne is now hidden (q_z51ne).
- still open: the junction where several dirt roads overlap still shows one wide brown wedge and a faint comb; road width at junctions is still not constant.
- no build has ever been installed or run on a phone.

## 04:50 IST - 0.4.34 (versionCode 56) - junction discs, mitred dirt roads
Shipped 0.4.34 / vc56, armv7 only, 38,487,675 bytes, sha256 9af31c77be4934fef7f69778c57fd8036cc9b13b8713fd4c0192034e12188d6c
https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.34-armv7.apk

- dirt road arms are stroked with a mitred ribbon (_ribbon_mitre): each vertex offsets along the mitre of its two segments, clamped, so the width stays constant through a corner instead of fanning.
- junction discs: where two dirt polylines come within their half widths + 4 m, a node is placed (deduped at 16 m). A 9 m dirt disc + 11.6 m grass ring is drawn there and every arm stops 9 m short of the node.
- dirt roads get their collision body back: 0.4.33 `continue`d before it, so dirt roads had no StaticBody.
- treeline canopy heights 0.40/0.57/0.74 of tree height with bigger radii, so distant trunks no longer read as plantation columns (q_z52ne).

Honest state of the wedge the owner reported: the blue-probe render proves those brown shapes belong to the dirt road mesh, and after the mitre + discs they are still there, so they are the road arms themselves seen at a grazing angle, not fan triangles. A plain flat brown surface with hard edges reads as a wedge at that angle. The next step is real surface detail on the dirt (texture/noise + a darker wheel-track band), not more skirt.

Still open: no dirt texture exists in the assets, so mat_dirt is a flat colour; village road notch not chased; no build has ever run on a phone.

## 04:53 IST - 0.4.35 (versionCode 57) - procedural mitti texture
Shipped 0.4.35 / vc57, armv7 only, 38,487,675 bytes, sha256 0f8f6fb94b4622f8eb4d55d2b4558ee91d289b3aac860835682e4908726525d9
https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.35-armv7.apk

- `_dirt_texture()`: 256 px FastNoiseLite grain (coarse 0.035 + fine 0.16) lerped between #a88c6e and #fff2db, generated in code at startup, no asset, free. Applied to mat_dirt (dirt roads, verges).
- worn track band down the middle of each dirt road.
- Verified in q_z55chowk and q_z56chowk: the near road now shows grain instead of flat brown.

Owner's remaining items from 04:51, still open and NOT claimed:
- 30-40 cm alpha fade at the road edge (the edge is still a hard line; the grass skirt sits outside it).
- junction discs and road arms still leave a strip of grass between them at the chowk.
- the small orange-brown fragment at q_z54vill (x 630-680, y 310-330).
Owner has called the village done after the mitti texture: next work is the city ground floor. Do not touch the village again unless he asks.

## 0.4.63 — 27 Dec 10:06 IST (versionCode 85, repo me, user ko nahi bheja)
- Bus/truck side: 6 windows per side + pillars + windscreen + rear window + kerb door; truck cargo ribs. Verified in q_z286bus / q_z287truck (IBS_VEH close-up).
- Village: `_village_fill()` — 21 crop plots on rings 64/104/146 m at 7 spokes (soil #7d6446, meds, crop rows #7ba03c at 1.7 m pitch), mud walls on alternate plots, 14 cattle. Prints `village fill: plots=21 cattle=14`.
- Clouds: `_cloud_texture()` + `_build_clouds()` — 20 quads in one MultiMesh "Clouds", unshaded alpha, 60-130 m up. BILLBOARD_ENABLED draws nothing in compatibility renderer; each quad rotated to face map centre.
- Lake: contour-based `_build_lake()` rewritten (water_cells=2066 sand_cells=464, level 2.750) but still DISABLED in world.gd.
- Build: 38,557,849 B, sha256 eedf46ad…ac8a, gdc 139,604 B md5 336bac9af30f6f1b518fb724b5ba38d8, armeabi-v7a only, 42 tests pass.
- Next: building window shade contrast, highway roadside detail (dhaba/milestone/trees), cloud softness, village ground between plots, then lake.

## 27 Dec 10:36 — winding audit (unbuilt, working tree)
- Pavement fix (jaali): `_pavement()` ab poore block ki jagah 4.6 m ki 4 strips deta hai, joints sirf strips me (`_joint_strip()`), kerb alag `_kerb_ring()`. Grid gaya — q_z323pavefix (2x) me ghaas saaf.
- Winding checker: `IBS_WIND=1` (shot5.gd). SIGN ULTA tha — Godot ka front face cross product ke ULTE taraf hota hai. Sahi list: CityPavementJoints 14976/14976, VillageYards1 864/1024, VillageYards2 864/944, RoadFootpaths 5238/10476, CityAwningShade 148/252. Ground/VillageLanes/VillagePatches/Crops/RoadsDirt/DirtSkirt/GhatLampPool ki winding pehle se SAHI thi (IBS_GROUNDCULL=1 se proven).
- `fix_flat_winding()` (world_builder.gd, world.gd line ~119): in 5 meshes ke ulta-wound triangles flip (22,090), normals = -cross product se dobara, phir material copy par CULL_BACK. IBS_NOWIND=1 se skip.
- Do render: q_z334windoff (culling off) vs q_z333windfix6 (fix ke baad) — kuch gayab nahi, footpath saaf.
- 42 tests pass. Build nahi banaya.
- Agla: ghaas tile contrast wapas (0.26-0.40, darkening 0.16) + render, phir footpath close frame, badal, maroon dhabba, village ki teen.

### 27 Dec 10:41 — ghaas contrast wapas + culling DEBT
- Grass tile contrast restored (tile 0.24-0.40, lerp 0.50, darkened 0.16 at b>0.60); seamless `_tile_noise()` aur uv1_scale 1.6 jaise the waise. Render q_z341contrast: mottling wapas, jaali nahi.
- **DEBT (culling):** block-edge pavement strip ka material abhi CULL_DISABLED hai (mat_footpath ki copy). Dono winding orders CULL_BACK ke saath test kiye (IBS_PAVEMAGENTA=2 magenta probe) — strip dono me invisible. Isliye ye abhi double-sided hai, par ye HAL NAHI hai. Agla kadam: `_pave_strip` ki winding + normals ko IBS_WIND jaise probe se settle karo, phir culling ON.
- RoadFootpaths ki winding flip (fix_flat_winding) abhi bhi on hai; mat_footpath par culling band hone se uska faayda zero hai — ek rasta chunna hai (parent ka note).

## 27 Dec 10:50 — HUD safe-area layout (DONE, unbuilt) + bike/rider diagnosis
HUD (user ke video ka bug 2) — poora. `UITheme.safe_rect()` (mobile-only display safe area, `IBS_SAFEINSET="t,r,b,l"` test hook), `touch_controls.gd::_defs_for()` saare buttons safe rect ke kono se + padosi ke size se nikalta hai, fit na ho to sab ek saath 0.94 step chhota. Coins ka apna top-right corner (`top_reserved`). Edge margin 40 px (rounded corner ke liye). Purana bug: GAS top 554 vs II bottom 557 (3 px overlap), aur 1600-1612 wide par N2O vs RST overlap.
Numbers (IBS_HUDLAYOUT dump): 1600x720 = 40 px, 1920x1080 = 60 px, 2340x1080 = 60 px, 2400x1080 = 60 px — sabse tight button CAM. Utility circle 54 -> 40 px diameter (margin ke badle).
Tests 42 -> 66 (24 naye layout check: 4 size x 3 scale x 2 handedness).
Naye tools: `scenes/hudshot.tscn` (HUD render kisi bhi --resolution par), `scenes/bikeshot.tscn` (bike close-up + PART dump).

BIKE/RIDER (bug 1) — diagnosis, fix pending:
- Player bike glb (`assets/bikes/gully_100.glb`) me sirf do node hain: Body + Rider. Koi Steer/Wheel_Front/Wheel_Rear nahi.
- Isliye `_try_glb()` false deta hai aur `_build()` chalta hai; `_build_posed_rider()` (line 390) kabhi call hi nahi hota — wo sirf glb path me hai. `IBS_RIDERINFO=1` se proven: fw0/rw0/st0 sab null.
- Jo rider dikh raha hai wo `_build_rider()` (line 991) ka hai: ek capsule torso (0.15/0.17 radius tube + sphere caps), saada sphere helmet (0.145, metallic blue), arms shoulder se seedhe grips tak (T-pose jaisa), legs tank ke peeche chhup jaate hain.
- Fix ki list: torso chest/waist taper + collar, asli helmet (chin bar + visor plate + rear spoiler, chhota), elbows neeche-tang, legs/ghutne bahar dikhein, boots pegs par, rider ~0.92 scale ya bike bada, rear tyre ka size check.
- Safed slab (user ke video ke frame me tyre ke neeche): **RoadMarkings** — proven, `IBS_HIDE=RoadMarkings` se slab gayab, `IBS_HIDE=Ground` se bani rahi. Bike us paint ke oopar khadi hai. `_markings()` sirf 0.12/0.20 m chaudi paint banata hai, slab ~1.2 m — yani paint kisi teesri jagah se. THEEK NAHI KIYA (parent ka order: sirf naam).
- `scenes/bikeshot.tscn` me `IBS_UNDER=1` hook: bike ke neeche 6x6 m box me har mesh ka naam/size/albedo.

## 27 Dec 11:32 — RIDER fix (unbuilt)
- Asli wajah: `_try_glb` me wheel/steer nodes pehle hi lean pivot par ja chuke hote hain, isliye `inst.find_child` null -> `_build_posed_rider` kabhi nahi chala; glb ka baked `Rider` (T-pose mannequin, capsule + sphere) visible rehta tha.
- Fix: glb ka baked Rider hide + dono path ab `_build_rider()` (ek hi builder). Torso 4 elliptical sections (0.122/0.110/0.150/0.158, round), shoulder caps 0.058, helmet 0.122 shell + chin bar + visor + spoiler, dark shell colour (bike paint nahi), arms shoulder->elbow(-0.075)->grip (`_grip_x/_bar_y/_bar_z`), gloves bar par, legs hip->knee(0.200 side, -0.255 aage)->peg, boots pegs par, head seat+0.655.
- Rear tyre: NAHI badla — naapa: rear 0.63 = front 0.63 dia, rear width 0.161 vs front 0.149 (rear 2% chhota). "Bada" lagne ki wajah baked rider + tail/fender mass.
- Proof: build/q_b705_rider.png (1600x720, quality 2, camera `0 2.05 44.4 -> 0 0.95 40`).
- DEAD CODE: `_build_posed_rider` (line ~398) ab kisi se call nahi hota — delete karna baaki.

## 27 Dec 11:39 — rider polish + bug 3 ke naam (unbuilt)
- Baahein: `_grip_x` 0.375 -> 0.314 (0.26 + tank_w*0.18), elbow outward 0.035 -> 0.015, neeche 0.075 -> 0.105. Bar 0.63 m, shoulders 0.316. PASS (parent 11:34).
- Helmet ki bhoori skin line: neck ab skin nahi, KAALA collar (`Collar`, material `black`), top shell ke andar (head_c - 0.030). Visor 0.152 x 0.105. Crop par verified.
- Tail ka naap: body 0.26-0.28 m (z 0.30-0.60) vs rear tyre 0.161 -> 10-12 cm zyada, 100cc bike ka normal. Parent: WIDTH MAT GHATAO.
- BUG 3 ke do naam: (a) purana full-block pavement slab (103.4 x 103.4 m per block, poore block par joints) — already fixed (strips); (b) concrete roads `mat_concrete` #8a8d90: Village Road 9 m `kind: village` -> koi kerb/footpath nahi (code sirf city/ring/industrial par deta hai), pale grey ribbon, aur wo ZONE_CITY rect ke andar hai isliye HUD "Shahpur City" dikhata hai. Parent se ek video frame maanga hai pin karne ke liye.
- `_build_posed_rider` (line ~398) ab dead code — delete pending.

## 27 Dec 11:44 — 0.4.64 / vc86 SHIPPED (pushed, curl-verified)
- APK 38,583,167 B, sha256 19a851c796bfc5515bf6287b6ebf8bb8fe7c4aa19cc2dd62ea50f6352c41301b, versionCode 86, versionName 0.4.64, armeabi-v7a only (aapt2 on the APK). 66 tests pass.
- gdc: world_builder 146,188 B md5 480ec924484c2108378c7c3fdf73c2e3; bike_model 34,729 B md5 fd5751755e23b270027f5e9a7faa0233.
- URL: https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.64-armv7.apk (curl 200, content-length 38583167, "PK").
- Top panel fix: `_timer.visible = false` jab timer nahi chalta (khaali 26 px label poori line ki height le raha tha). Naapa: dark panel centre column par 59 px -> 23 px (1600x720).
- Parent ne bug 3 pin kiya: purana full-block pavement slab (uske frames 1042/1045/1049) — working tree me already fixed, ab build me.
- PENDING: rider ka pehla 0.5 s frame verify (parent ka point 5); `_build_posed_rider` dead code delete; HUD ka asli-frame proof naye build se.

## 27 Dec 12:25 - grey car body rebuilt (no build this run)
- Root cause: `scripts/traffic/traffic_vehicle.gd` car branch was one 1.8 x 0.58 x 4.3 slab on the
  road with a cabin box; `_windows()` put thin plates on all four cabin faces so the cabin read as a
  dark stripe; wheels sat inside the body width and poked out below it; taillights were at body
  mid-height (y 0.61), so they read as red patches on the flank.
- New car: floor 0.30, belt 0.88, body 1.66 x 0.58 x 4.30, bonnet 1.30 long top 0.99, boot 1.04 top
  1.00, cabin 1.52 x 0.56 x 2.06 top 1.44 + 3.5 cm roof lip; two side panes per side with a pillar,
  separate windscreen and rear glass; wheels at +-0.70 under the body with a hubcap disc filling the
  torus hole; headlights on the nose face, taillights on the tail face, both at y 0.80.
- New tool `scenes/vehicleshot.tscn` + `scripts/tools/vehicleshot.gd`: one kind per shot with three
  angles, optional body hex (`-- car_g10 car e6e6e6`), saves to /tmp.
- Verified: 10 close-up iterations inspected by eye, one in-game hudshot frame, `TESTS 66 passed,
  0 failed` (headless desktop).
- OPEN: in the close-up side view the far-side wheel rises above the body's lower edge on the flank,
  i.e. the body's side face is not occluding it. Invisible at game distance. Next: find it, then
  build 0.4.65 / vc87.
- Renders: /downloads/car_before_after.png, crop_car_g10_a/b/c.png, q_v500_after2.png.

## 27 Dec 12:33 - 0.4.65 / vc87 pushed (car body v2, all four parent items)
- Boot closed: rear panel from sill 0.30 to lid 1.00, boot lid seam, rear window. Parent's test frame
  (camera 8 m directly behind at 1.55 m) shows a closed back with two taillights and a rear window.
- Wheel arches are real openings: lower body built in three segments (2 cm proud of the upper body so
  no coplanar crack), dark cavity box behind each wheel. One wheel per axle from the side.
- Roof plate deleted; the cabin top is the roof, flush with the windscreen.
- Headlight 0.30 x 0.11, inset 0.015. Door seams (dark) and mirrors (body colour) added.
- Build: 0.4.65, versionCode 87, 38,591,744 B, sha256 0ad34f0a5ff4f900b89153f7bca03c54e39c4bde44790acd2c17d3513a8f5cf6.
  URL https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.65-armv7.apk
  curl 200 + content-length 38591744 + "PK". Manifest carries version name 0.4.65; versionCode 87
  comes from export_presets.cfg (aapt2 was not found on the box this run, so not read from the APK).
- Tests: TESTS 66 passed, 0 failed (headless desktop, final code).
- Open cosmetics: arch cavity is #101216 (reads black in close-up); a 1 px light line along the flank
  at y 0.66 where the lower panels meet the upper body.
- Next: rider 0.5 s first-frame (IBS_EARLY hook in scripts/tools/bikeshot.gd), then the queue below.

## 27 Dec 12:37 - car polish pass 1 (no build)
Fixed and seen on the render: rear window narrowed to 70% of cabin width / 38% height with a body
border; arch cavity now shadow grey (#3d424a, own "Arches" node) instead of near-black; the light
line across the wheels was the floor pan's side face (1.66 -> 1.40 wide), gone; headlight 0.26 x 0.10,
depth 0.03, 5 mm proud; rear panel made 2 cm narrower (it was coplanar with the body sides, z-fight).
OPEN 1: a light vertical strip with a stepped right edge at the cabin's left edge in the behind view
(vehicleshot view d). Ruled out: rear-panel coplanarity (fixed, strip remains) and the window pane
edge (thinned to 0.01 and 4 mm proud, strip remains). Next: name it with IBS_NAMES / a mesh dump.
OPEN 2: body corners are still 90 deg with big diagonal facets at 3/4 angles - needs a light chamfer.
No 0.4.66 build until both are done. Renders: /downloads/crop_car_v5_d.png, crop_car_v5_b.png.

## 27 Dec 12:39 - light strip diagnosed (mirror ruled out)
Diagnostic: mirror box removed from the car and view d re-rendered (crop_nomirror_d.png). The small
grey tab on the RIGHT disappeared (that was the mirror); the big light panel on the cabin's LEFT
stayed. So the panel is the cabin's left side face being drawn from the wrong side: the camera is at
x +0.4, the face is at x -0.76 with normal -x, so it must not be visible - we are seeing the inner
surface with a flipped normal. Lead: check MeshBuilder.box() winding / normal for one side. Mirror
code restored unchanged afterwards.

## 27 Dec 13:00-13:11 - box() winding fixed, 0.4.66 / vc88 pushed
- Root cause of the light panel on the cabin: MeshBuilder.box() wound all six faces anticlockwise;
  Godot front faces are clockwise, so every box in the game drew its inside surface with a flipped
  normal. Proved with scenes/boxface.tscn (one box, red inner core): red on every face before, grey
  after.
- Fix: quad_out() in scripts/vehicles/mesh_builder.gd, box() routes its six quads through it. One
  place, whole game. IBS_OLDWIND=1 restores the old winding so an A/B frame of the same view can be
  taken (used for the three-place check below).
- Side effect found and fixed: with correct winding the body hides the lamp boxes, which had only
  been visible through the inside-out rear face. Taillights moved 3 cm proud of the rear panel.
- Rear panel now cw + 0.002 wide (was cw - 0.02): the 1 cm step on the body's edge is gone and no
  side faces are coplanar with the body's.
- Whole-game check: same camera, three places (city street -40,6,-30; top-down 0,70,-10; village
  -420,6,200), old winding vs new. Nothing broken, no inverted surfaces; lighting reads correctly
  (frames slightly brighter). /downloads/ab_city.png, ab_top.png, ab_village.png.
- In-game spawn frame inspected: /downloads/q_v500_after3.png - HUD, bike, traffic, buildings fine.
- TESTS 66 passed, 0 failed (headless desktop, my own run, final code).
- Build 0.4.66 / versionCode 88: 35,603,965 B, sha256 8d869a07225475b744f7e4499eb242ccfbcf1dc502c7976348d0383020cf70e8.
  URL https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.66-armv7.apk
  curl 200 + content-length 35603965 + "PK" + sha256 matches. versionName 0.4.66 read from the APK's
  AndroidManifest; versionCode 88 only from export_presets.cfg (no aapt2 on the box).
  gdc: mesh_builder 7,124 B md5 efcfc28bee1ed05e4c883e8a779a730c; traffic_vehicle 10,826 B md5
  1c001ef50501bf02b4cb5dd015f44c3e.
- OPEN: this APK is 3.0 MB smaller than 0.4.65 (35.6 vs 38.6 MB). Counts match source (62/62 .gd,
  39/39 scenes, 119 asset files) so nothing is missing, but the size drop is unexplained. Re-export
  cleanly and compare before treating the size as normal. The export also printed "cannot connect to
  daemon at tcp:5037" at the end (adb one-click deploy), after the APK was written.
- OPEN: body corners are still 90 deg, no chamfer yet. Rear window right edge and rear panel step
  look clean in the new behind view; parent to confirm on the frame.
- Diagnostics still in the tree: IBS_CABINRED (per-face coloured cabin) and IBS_OLDWIND (old
  winding). Both env-gated, no effect in a normal run.

## 27 Dec 13:45-14:05 - keystore backup, gradle build works, 3 MB explained (no build shipped)
- Keystore backed up to Drive and verified: ~/.local/share/godot/keystores/debug.keystore, 2,666 B,
  sha256 ac412d2bd0d5ae494728b056c9934e0b5eb5f4c5807ffb2c0bcf748e7d63960a. Drive file
  "ibs3d-debug.keystore" id 1KFq58bdRjIxVD2SCryejtP4p1iVOS9UB (mohammadzama000@gmail.com). Downloaded
  back: same sha256; keytool on the copy: alias androiddebugkey, cert SHA256 D7:AF:10:15...30, which
  is exactly 0.4.65's signing certificate.
- Gradle export was failing on "Code Signing: Could not find release keystore". Fixed by setting
  keystore/debug and keystore/release to that file (androiddebugkey/android) and use_gradle_build=true.
  The failing task :packageInstrumentedRelease is Godot's own APK variant, not androidTest.
- On this 1-CPU box `godot --export-release "Android"` cannot finish inside one 120 s command: it
  spends the whole window in "Checking build directory..." / asset staging. Direct
  `./gradlew assembleInstrumentedRelease` works (66 tasks, 46 s warm) but bypasses Godot's properties,
  so its APK has no versionName and no signature. With -Pexport_enabled_abis="armeabi-v7a|" it is
  35,247,684 B, armv7 only, still unsigned.
- CORRECTION to the earlier note: the 3 MB is NOT a different engine binary. The gradle APK's .so is
  67,388,228 B, the same as the template export's. 0.4.65's .so was 73,542,396 B because it was
  UNSTRIPPED. So the difference is unstripped .so (+2.55 MB compressed) + multidex (12 dex vs 1) +
  v1 signing files. Game content is identical: traffic_vehicle.gdc 10,826 B md5
  1c001ef50501bf02b4cb5dd015f44c3e, mesh_builder.gdc 7,124 B md5 efcfc28bee1ed05e4c883e8a779a730c in
  both APKs.
- 0.4.66 template APK in the repo (35,603,965 B, armv7, v2-signed with the same debug key, versionName
  0.4.66) has the same content; parent's decision pending on whether that packaging may ship.
- Still open: corner chamfer; IBS_FREEZE to also freeze clouds and signal colours for A/B.

## 27 Dec 14:05-14:08 - packaging patterns measured with aapt2 (decision data)
- aapt2 IS on the box: ~/.local/share/godot/android-sdk/build-tools/34.0.0/aapt2 (earlier note said it
  was missing - that was the tools box; use `aapt2 dump badging` for versionCode/versionName from now on).
- 0.4.64 (the build that ran on the owner's phone): 38,583,167 B, 13 dex, META-INF/ANDROIDD.SF + .RSA,
  .so 73,542,396 B, armv7 only, versionCode 86, versionName 0.4.64 -> GRADLE pattern.
- 0.4.65: same pattern, 38,591,744 B, versionCode 87.
- 0.4.66 template build: 35,603,965 B, 1 dex, no v1 signing, .so 67,388,228 B, versionCode 88,
  versionName 0.4.66. versionCode is +1 over 0.4.65, so an in-place update would install.
- Parent's rule: 0.4.64 is gradle-pattern, so the template packaging is suspect and must not ship.
- Next: build the gradle APK directly with Godot's own properties (assets are already staged):
  cd android/build && ./gradlew assembleInstrumentedRelease -x lintVitalAnalyzeInstrumentedRelease
  -x lintVitalInstrumentedRelease -Pexport_enabled_abis="armeabi-v7a|" -Pexport_version_code=88
  -Pexport_version_name=0.4.66 -Prelease_keystore_file=<debug.keystore>
  -Prelease_keystore_password=android -Prelease_keystore_alias=androiddebugkey
  then check with aapt2: versionCode 88, versionName 0.4.66, armv7 only, 13 dex, META-INF v1 signing,
  .so 73,542,396, ~38.5 MB.

## 27 Dec 14:08-14:13 - gradle flavor trap (no build)
- `assembleInstrumentedRelease` does NOT build the game: its APK is package com.godot.game.instrumented,
  versionName "0.4.66-instrumented", 114 entries, 2 assets, 0 gdc. "instrumented"/"mono" are test
  flavors; the real app is the "standard" flavor (assembleStandardRelease).
- My repeated Godot export attempts (killed at 120 s) leave the staging half-done: android/build/build/
  assets now holds only 2 entries, so any gradle build right now produces an APK with no game data
  (27,482,623 B). Assets must be re-staged before building.
- Next run recipe: (1) re-stage with the Godot export (repeat until assets/*.gdc are back), (2)
  ./gradlew assembleStandardRelease -Pexport_enabled_abis="armeabi-v7a|" -Pexport_version_code=88
  -Pexport_version_name=0.4.66 -Prelease_keystore_file=<debug.keystore> -Prelease_keystore_password=android
  -Prelease_keystore_alias=androiddebugkey, (3) aapt2 dump badging must show
  com.zamastudio.indianbikesimulator3d / 88 / 0.4.66, (4) extract mesh_builder.gdc and
  traffic_vehicle.gdc from the APK and compare md5 with 0.4.65's - they must DIFFER (the quad_out fix
  lives in mesh_builder.gd, the car work in traffic_vehicle.gd). A same-md5 means the old code was
  packaged and the build must not ship.
- Never put a real keystore password on the command line (debug keystore's android/android is fine).

## 27 Dec 14:40-14:55 - 0.4.67 built with gradle (awaiting ship decision)
- Route that works on this box: stage the payload into android/build/src/main/assets (that is where
  gradle reads assets, not android/build/build/assets), then
  ./gradlew assembleStandardRelease -Pexport_enabled_abis="armeabi-v7a|" -Pexport_version_code=89
  -Pexport_version_name=0.4.67 -Pexport_package_name=com.zamastudio.indianbikesimulator3d
  -Pperform_signing=true -Pperform_zipalign=true -PdoNotStrip=true
  -Prelease_keystore_file=<debug.keystore> -Prelease_keystore_password=android -Prelease_keystore_alias=androiddebugkey
  (repeat the same command when it hits the 120 s cap; tasks advance each time).
- build.gradle now sets multiDexEnabled true, enableV1Signing/V2Signing/V3Signing true, and
  keepDebugSymbols for jniLibs. export_presets.cfg carries version/code=89, version/name="0.4.67".
- 0.4.67: 35,448,347 B, sha256 9ca4abfe172f5c67b0ab8ead7001cd296300605a912aba2768e7ac4bd879157f,
  URL https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.67-armv7.apk
  curl 200 + PK + sha256 match. versionCode 89, versionName 0.4.67, armv7 only, 450 assets, 63 gdc.
  Signing profile matches 0.4.64 exactly: v1 false, v2 true, v3 true, same debug cert.
  gdc differ from 0.4.65 as required: mesh_builder 7,124 B efcfc28b... (was 6,981 B 533b7e58...),
  traffic_vehicle 10,826 B 1c001ef5... (was 9,333 B ef1be500...).
- Cannot match 0.4.64 on two counts, with the reason measured: dex count 1 vs 13 (AGP 8 native
  multidex; the extra dex were legacy multidex from the older template) and engine .so 67,388,228 vs
  73,542,396 (the template's godot-lib.template_release.aar ships 67,388,228; 0.4.64's was unstripped;
  both report 4.8.stable.official). No NDK strip tool on the box, so byte equality after stripping is
  unproven and was not claimed.
- 0.4.64 was NOT minified: dexdump shows full class names, 3,581 classes in classes.dex.
- box_chamfer() added to mesh_builder.gd (octagonal prism, same winding convention) but not yet used
  on the car. Backups of the two edited scripts: /tmp/mesh_builder.gd.bak, /tmp/traffic_vehicle.gd.bak
  (note: /tmp does not survive a sandbox rebuild).

## 27 Dec 14:55-14:59 - chamfer on the car (no build)
- box_chamfer(centre, size, cut) in mesh_builder.gd: a box whose four vertical corners are cut at
  45 deg (octagonal prism, same winding convention as box()). First version failed to parse (untyped
  Array -> "cannot infer type of mid"); fixed with Array[Vector2] and typed locals.
- Applied to the car: upper body cut 0.05 m, cabin 0.045 m. IBS_NOCHAMFER=1 restores the plain box,
  so the A/B comes from one binary.
- A/B (IBS_FREEZE=1 both sides, same cameras, vehicleshot views a/b/d): the chamfer shows as a thin
  45 deg facet on the body's rear corners and softer cabin corners; mean pixel diff ~0.0/255 because
  a 5 cm cut is sub-pixel at 8 m. Renders: /downloads/chamfer_side.png, chamfer_d.png, chamfer_a.png.
- TESTS 66 passed, 0 failed (headless desktop, my own run, after the mesh_builder change).
- Not built. 0.4.68 / versionCode 90 is next; 0.4.67 (vc89) is the newest in the repo and the build
  the parent is shipping.

## 27 Dec 15:00 - chamfer at 15/12 cm (visible; awaiting size decision)
- Parent's read on 5 cm was right: the silhouette did not change (full-frame mean abs diff ~0.0, no
  pixel above threshold). Cut raised to 15 cm on the body, 12 cm on the cabin.
- Measured with IBS_FREEZE=1, same cameras, one binary (IBS_NOCHAMFER=1 turns it off):
  view a full 0.143 / car area 1.74 / 3,313 px changed / max delta 108; view b 0.083 / 0.81 / 2,342 /
  142; view c 0.191 / 1.64 / 3,316 / 142; view d 0.125 / 5.67 / 3,032 / 182; view e 0.113 / 5.14 /
  3,032 / 182.
- Frames: /downloads/chamfer2_a.png (view a, 3x), chamfer2_d.png (view d, 4x). The body's rear corner
  facet and the cabin's bevel are visible in both.
- TESTS 66 passed, 0 failed (headless desktop, my own run).
- Open: keep 15/12 or dial back to 10/8. Next design point from the parent: the car's faces are flat
  colour with no gradient, which is the other half of why it still reads as a box - corner AO /
  vertex-colour shading is the next job after the chamfer number.
- No build. 0.4.68 / versionCode 90 after the parent's go-ahead.

## 27 Dec 15:05-15:13 - vertex-colour edge shading (no build; one artifact left)
- Chamfer stays at 15 cm body / 12 cm cabin (parent's decision).
- Added to mesh_builder.gd: _v_col, tri_col, _edge_col, quad_grid (a quad split into segs x segs
  cells with a colour gradient that darkens toward the edges) and box_chamfer_shaded (chamfered box
  built from quad_grid sides plus a light-centre/dark-rim cap fan). body_mat now sets
  vertex_color_use_as_albedo. Car body, cabin, bonnet, boot deck and rear panel all use it, with
  segs 10 and dark 0.88 (body/lids) / 0.90 (cabin). IBS_NOSHADE=1 turns it off for A/B.
- Measured (IBS_FREEZE=1, one binary): chamfer-only vs chamfer+shading - view a full 1.014 / car area
  7.25 / 48,777 px / max 187; view d full 0.763 / car area 8.96 / 37,809 px / max 108.
  Frames: /downloads/shade_a3.png, shade_d3.png.
- Flat colour had been hiding overlapping panels; three were fixed while doing this: bonnet/boot now
  start 2 cm inside the body (were coplanar with its top face), the boot deck is 1 cm shorter than the
  rear panel's front face (they overlapped), and the lower body's rear segment stops 3 cm short of the
  panel. One faint dithered band still shows on the rear panel between the taillights at 4x zoom.
  Real fix: build the car's rear as one piece instead of a panel plus a segment - next run.
- TESTS 66 passed, 0 failed (headless desktop, my own run, final code).
- No build: the Godot export cannot finish staging inside one 120 s command on this 1-CPU box, and
  building from the stale staged payload (android/build/src/main/assets, still 0.4.66 code) would ship
  old scripts. 0.4.68 / vc90 waits until staging completes.

## 27 Dec 15:14-15:40 - 0.4.68 / vc90 built and pushed (chamfer + shading + rear fix)
- The mottled band on the rear panel: the panel's rear face and the body's rear face were BOTH at
  z = 2.15 - two faces on the same plane. Panel moved 2 cm proud (z 2.05..2.17). Band gone, checked at
  2.6x zoom (/downloads/art_fix_d.png).
- Export cache trap: .godot/exported was serving compiled .gdc from before my edits, so an export
  produced the OLD scripts (mesh_builder.gdc still 7,124 B efcfc28b). Always compare the payload's
  .gdc md5 against the previous build. Fast route that works here: set
  gradle_build/use_gradle_build=false, run the template export (~35 s) to get a fresh payload,
  extract assets/* into android/build/src/main/assets (delete its dexopt/), set the flag back to true,
  then run gradle.
- 0.4.68: 35,481,923 B, sha256 6c04c3483d6f1ff5f38c7ab8dd5263b18aa2225145ce881bbdd80895efdadd33,
  URL https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.68-armv7.apk
  curl 200 + PK + sha256 match, versionCode 90, versionName 0.4.68, v2 + v3 signed, armv7 only,
  450 assets / 63 gdc. Payload code: mesh_builder.gdc 10,542 B c54daae4..., traffic_vehicle.gdc
  11,497 B 3e7fee4c... (both differ from 0.4.67).
- Push note: a full clone of zama-builds is too slow here (3+ GB, times out); `git clone --depth 1
  --filter=blob:none --no-checkout` plus `sparse-checkout set --no-cone '/ibs3d/BUILD.md'` works in
  ~36 s, then add the APK and push HEAD:main.
- Parent's next list (car still reads as a box, and they are right): roof narrower than the beltline
  (today the difference is 0, they want at least 15 cm total), real wheel arches with the tyre inside,
  a separate rear bumper 3-4 cm out with a number-plate recess, a tailgate seam, roof rails or a
  slight roof curve. Every change measured as % of silhouette pixels changed, target 10%+.

## 27 Dec 15:40-15:44 - cabin taper + wheel arches (no build; awaiting parent's direction)
- box_taper_shaded() added to mesh_builder.gd: bottom ring and a smaller top ring joined by graded
  side quads plus light-centre/dark-rim caps. Cabin now 1.52 m at the beltline and 1.36 m at the roof
  (16 cm total narrower) and 14 cm shorter at the top; side and rear panes moved in to sit on the
  tapered wall.
- Wheel arches: the lower body panels now run down to y = 0.20 (was 0.30) and the openings are
  0.70 wide instead of 0.76 (the tyre is 0.63), so the wheels sit inside the arch instead of hanging
  below a flat floor.
- Silhouette change vs 0.4.68, measured as pixels where the car mask (non-background) differs:
  side 6,702 px = 5.5%, 3/4 3,530 = 3.9%, 8 m behind 3,392 = 4.6%. Taper alone was 1.5-1.8%.
  The parent's 10% target is not reached and was reported as such.
- Frames: /downloads/arch_a.png, arch_b.png, taper_a.png.
- TESTS 66 passed, 0 failed (headless desktop, my own run).
- Asked the parent to choose: (a) wider taper 24 cm (~7-8%), (b) change roof height / beltline
  (bigger change, changes the car's character), (c) keep 4-6% and spend the effort on detail instead
  (bumper, number-plate recess, tailgate seam, roof rails). Suggested (c).

## 27 Dec 15:44-15:49 - car profile work (no build)
- box_taper_shaded(): bottom ring and a smaller top ring - the cabin is now 1.52 m at the beltline and
  1.36 m at the roof, 14 cm shorter at the top.
- Lower body panels run down to y 0.20 and the openings are 0.70 wide (tyre 0.63), so the wheels sit
  inside the arches instead of hanging below a flat floor.
- arch_lip(): a semicircular body-coloured lip (tyre radius +1.2 cm to +5.8 cm) on both flanks of each
  wheel. The dark #3d424a cavity box is GONE - it was a painted panel, not shadow, and it made the
  opening read as a hole. With body_mat's vertex colours the lip first came out dark red; it now has
  its own plain material.
- slab_shaded(): a box whose top face slopes. Bonnet drops 10 cm toward the nose (0.99 -> 0.89), the
  deck 8 cm toward the tail (1.00 -> 0.92), so the three top heights are distinct (bonnet < deck <
  roof) as the parent's rule asks.
- Bumpers: separate bars front and rear, 10 cm deep, 2-3 cm proud, albedo 22% darker.
- Cumulative silhouette change vs 0.4.68: side 9.5%, 3/4 8.0%, rear 7.3% (steps: taper 1.5-1.8,
  arches 3.9-5.5, slopes 1.4-2.0, bumpers 0.9-1.5).
- Frames: /downloads/profile_all.png (3/4, side, rear; left = before each step, right = after),
  archlip_b2.png, slope_b.png, taper_a.png.
- TESTS 66 passed, 0 failed (headless desktop, my own run).
- Still open: the windscreen is a vertical wall between bonnet and cabin (the parent's "no straight
  wall" rule is not satisfied there yet) and there is no shoulder crease. Asked whether to do those
  before building 0.4.69 / vc91.

## 27 Dec 15:50-16:01 - 0.4.69 / vc91 (final car geometry round)
- Windscreen rake: the roof's front edge sits 25 cm behind the cabin's base (box_taper_shaded
  gained a top_offset), the rear glass leans 7 cm forward, and both panes are rotated onto the
  raked faces. Side panes re-cut to stay inside the new A- and C-pillars.
- Shoulder crease: a 1.5 cm ridge along the beltline on both flanks.
- Bumpers: fixed charcoal #34373d. They used to take a darkened random palette colour, which is
  why one build showed olive bumpers and another blue.
- Cumulative silhouette vs 0.4.68: side 10.5%, 3/4 8.6%, rear 7.2%.
- Built and pushed: 35,486,036 B, sha256 8bfc73b46f56bf27378064ed50d71f5935b313f12e54fa64fc676a56c132d4c8
  https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.69-armv7.apk
  aapt2: versionCode 91, versionName 0.4.69, armeabi-v7a only. apksigner: v1 false, v2 true, v3 true,
  cert d7af1015... (same debug key).
  gdc: mesh_builder 13,486 B db432f19..., traffic_vehicle 12,489 B e285b37c... - both differ from
  0.4.68 (10,542 / 11,497), so the new code is inside the APK.
- INCIDENT: the first push deleted ibs3d/BUILD.md from the repo (a blob-filtered clone left the file
  unreadable, so `git add -A` staged it as a deletion). Restored in the next commit from the parent
  revision; the file is back with the 0.4.69 entry. Lesson: with --filter=blob:none, never `git add -A`;
  fetch the specific files first or write the file explicitly.
- Renders: /downloads/rake_final.png (3/4, side, rear-quarter, 8 m behind).

## 27 Dec 16:03-16:09 - traffic colour audit (read-only, no game code changed)
Three findings, all measured with new diagnostic tools (scripts/tools/tintcheck.gd,
scripts/tools/leakcheck.gd + scenes/tleak.tscn). No fix applied - the parent asked for the
audit only, the fix waits for their answer.

1. A CAR CHANGES COLOUR EVERY TIME IT IS RECYCLED. `_recycle()` calls `setup()`, and `setup()`
   calls `_build_body()`, which picks `color = list[randi() % list.size()]` again. Measured: 12
   setups of one car gave 8c2f2f, 5a6472, 3f6b45, 3f6b45, c9c1a8, 5a6472, 5a6472, c9c1a8, 3f6b45,
   8c2f2f, c9c1a8, c9c1a8 - 12 draws, 4 distinct colours. RECYCLE_DIST is 260 m, so every car
   re-rolls its paint whenever it falls behind the player and comes back ahead.
2. MESH LEAK ON EVERY RECYCLE. `_build_body()` adds 7 MeshInstance3D (Bumpers, Body, Glass,
   Wheels, ArchLips, Lights, Taillights) and never removes the old ones; `add_child` renames the
   duplicates. Measured: one car after 12 setups carries 84 MeshInstance3D (7 x 12), truck/bus/
   auto/bike 60 (5 x 12). Live world at t=0: 277 MeshInstance3D, 16 vehicles (8 car, 2 each of
   auto/bike/truck/bus). So the count grows without limit during a ride.
3. RUNTIME ERROR EVERY SIGNAL PHASE. `_apply_signal_visuals()` line 284 assigns
   `s.get("red")` into a typed MeshInstance3D and the instance is already freed. The project's own
   audit scene reproduces it: 6 errors in a 60 s sim. The signal visuals therefore skip updating on
   those phases.
4. Palette sizes: car 6, truck 3, bus 3, auto 2, bike 2. 8 cars into 6 colours means at least two
   cars on the road always share a colour; the 12-draw sample above hit only 4 of the 6. All
   pedestrians share one colour (#4a5a6a).
5. `seed(987654)` runs only under IBS_FREEZE, so normal sessions do vary - that part is fine.

## 27 Dec 16:10-16:22 - 0.4.70 / vc92: traffic paint, mesh leak, traffic lights
- traffic_vehicle.gd: `setup()` split. Meshes are rebuilt only when `kind` changes or the paint
  differs; `_clear_meshes()` frees the old MeshInstance3D before a rebuild. `paint` is a member and
  is picked once. `palette_for()` is static so the manager can read it.
- Palettes: car 14, truck 6, bus 6, auto 4, bike 4. Manager keeps `_used_paints` and hands each new
  vehicle a colour not already on the road; a kind change re-picks from the new palette.
- Pedestrians: 8 paints cycling instead of one flat #4a5a6a.
- Traffic lights: InstanceBatcher.flush() batches and frees every mesh under the world root whose name
  starts with "@". The two lamp meshes were auto-named, so they were batched away and the signal dicts
  held freed refs - 6 errors per 60 s and both lamps permanently lit. Lamps now get unique names
  (SignalLamp1..N) and stay live. `_apply_signal_visuals` also guards with is_instance_valid.
- Measured after the fix: 20 recycles -> 1 paint, mesh count 7 (car) / 5 (others) unchanged; kind
  change car->truck -> 5 meshes, paint re-picked; live world 273 meshes at t=0 and 273 after 180 s
  (growth 0); signals show two states true/false and false/true with 0 invalid refs; peds 8 paints.
- TESTS 66 passed, 0 failed (headless desktop). tcheck: overlaps_under_3m=0, wrong_side_hits=0.
- Built and pushed: 35,492,364 B, sha256 04863e4e15860a3865676f8cfec4db81b46ad8aaf24770d67b40c3c6cbade580,
  https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.70-armv7.apk
  aapt2 vc92 / 0.4.70 / armeabi-v7a; apksigner v2+v3, same key. gdc: traffic_vehicle 13,368 9e745cd6,
  traffic_manager 11,431 44cdc693, world_builder 145,720 68784409, mesh_builder 13,486 db432f19 (untouched).
- Frame: /downloads/reg_070.png (HUD shot - bike, HUD, minimap, traffic all normal).

## 27 Dec 16:24-16:26 - material and vertex audit of traffic (read-only)
New tool: scripts/tools/matcheck.gd (material/memory cost), scripts/tools/vertcheck.gd (per-part
vertex counts).
- One StandardMaterial3D = 4.6 KB (measured by creating 1000 and reading the MEMORY_STATIC delta).
- 16 vehicles carry 96 material sets = 442 KB of the 9,118 KB (9.1 MB) the traffic costs: 4.8%.
  Geometry is 95.2%. Decision: do NOT share materials - the saving is ~400 KB.
- 16 vehicles = 244,008 vertices. One car = 28,392: Body 22,272, Bumpers 3,552, Wheels 1,920,
  ArchLips 288, Glass 216, Lights 72, Taillights 72. A bike is 1,188, so a car is 24x heavier.
  8 cars on the road = ~227,000 vertices of traffic.
- The vertex-colour shading grid costs 9,408 verts per car: with IBS_NOSHADE=1 the car drops to
  18,984 (body 12,864).
- Heaviest spots: the body (22,272) and the two bumper bars (3,552 for two small bars, because
  box_chamfer_shaded uses segs=6, a 6x6 grid per face).
- Proposed next step (waiting for the parent's go-ahead): bumper segs 6 -> 2 and fewer body shading
  rings, target ~15,000 verts per car, with an A/B frame to prove the look holds.

## 27 Dec 16:26-16:36 - 0.4.71 / vc93: traffic vertex count cut
- segs reduced only where the grid was pointless: bumpers 6 -> 2, upper body and the three lower
  panels 10 -> 6, rear panel 10 -> 4, cabin 10 -> 6, bonnet/deck slabs 6 -> 4. No silhouette,
  chamfer or arch geometry touched.
- Vertices per vehicle: car 28,392 -> 10,632 (bumpers 3,552 -> 480, body 22,272 -> 7,584);
  truck/bus 2,676, auto 1,896, bike 1,188 unchanged (they were already plain boxes).
- Whole world per frame: 1,413,937 -> 1,320,507 primitives (-6.6%, 93,430 triangles). Draw calls
  788 -> 783; traffic is 96 of them. Fewer vertices cannot change draw calls - that lever would be
  batching vehicles into a MultiMesh, a separate job.
- Look check: 8 m and the other angles, pixel diff 0.09-0.36% of the frame, no banding, no broken
  edges. /downloads/lowpoly_ab.png (left before, right after) and /downloads/reg_071.png (HUD frame).
- TESTS 66 passed, 0 failed. tcheck overlaps_under_3m=0, wrong_side_hits=0.
- Built and pushed: 35,499,497 B, sha256 e9a5107ec7b1722723a512d86478885f43cd831ed671da07f7fe658f70f96aa7,
  https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.71-armv7.apk
  aapt2 vc93 / 0.4.71 / armeabi-v7a; apksigner v2+v3. gdc traffic_vehicle 13,374 77c7fee4 (changed),
  traffic_manager 11,431 44cdc693 (untouched this round).
- New tools: scripts/tools/matcheck.gd, vertcheck.gd, drawcheck.gd + scenes/tdraw.tscn.

## 27 Dec 16:37-16:39 - where the triangles are (read-only profile)
New tools: scripts/tools/perfcheck.gd (+scenes/tperf.tscn, per-node list), perfcat.gd (+scenes/tcat.tscn,
category totals). No game code touched.
- Whole world, summed from the live scene tree: 1,282,977 triangles, 828 draw-call estimate, 21,010
  objects. The rendered frame reports 1,320,507 primitives / 783 draw calls; the difference is culling.
- By category:
  vegetation 526,678 (41.1%), 28 dc, 4,806 objs
  buildings 419,568 (32.7%), 70 dc, 154 objs
  other 105,515 (8.2%), 98 dc, 14,720 objs
  road/ground 95,980 (7.5%), 9 dc
  props/lights/signs 81,436 (6.3%), 429 dc, 1,003 objs
  traffic 36,136 (2.8%), 116 dc
  player 17,584 (1.4%), 77 dc
  sky 80 (0.0%), 1 dc
- Biggest single items: grass_large 172,928 (772 instances x 224 tris), CityShopFronts 88,460 in one
  mesh, VillageTreelineCanopy 65,730 (939 x 70), second grass batch 57,792 (258 x 224), palm leaf
  batches 49,500 each, CityBuildingDetail 35,040, Ground 32,768, an unnamed 14,164-instance multimesh
  at 2 tris each (28,328).
- Draw calls: props/lights/signs alone is 429 of 828 (52%); traffic 116; other 98; player 77;
  buildings 70. So the frame's draw-call cost is mostly loose prop MeshInstances, not vehicles.
- Routes and expected savings (not implemented): grass clumps as cross-quads (~12 tris) saves about
  218,000 tris (17% of the world); building LOD beyond 80 m and decimating CityShopFronts; batching
  static props per material into MultiMesh could remove ~380 of the 828 draw calls.

## 27 Dec 16:40-16:51 - 0.4.72 / vc94: props batching + vegetation culling (graphics plan Step A)
- Props batching rewritten in world_builder.batch_static_props(): keyed on the MESH plus a material
  signature (texture path or texture object id, albedo colour, metallic, roughness, emission,
  transparency) instead of the material OBJECT. The kit makes a fresh material per instance, so the
  old key gave one batch per prop: 429 prop draw calls for 1,003 objects. Now 235.
- Vegetation culling in InstanceBatcher.flush(): grass/plant/tree batches over 16 instances are split
  into 60 m cells, each MultiMeshInstance3D placed at its cell centre with the instances relative to
  it, visibility_range_end 70 m + 15 m fade. Geometry untouched.
- Frame: 783 -> 667 draw calls (-15%), 1,320,507 -> 759,661 primitives (-42%).
- TESTS 66 passed, 0 failed.
- Built and pushed: 35,511,679 B, sha256 33cc28ab86a6daf1453605d3b60b88d3df963f89703eb6a811804e9e71caa279,
  https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.72-armv7.apk
  aapt2 vc94 / 0.4.72 / armeabi-v7a; apksigner v2+v3. gdc: world_builder 147,822 9fe4d9e5,
  instance_batcher 5,475 ed3f1c21, world 14,213 2efede52, traffic_vehicle 13,374 77c7fee4 (untouched).
- TRIED AND REVERTED: merging different-coloured props into one batch with MultiMesh instance colours.
  It would have taken props below 235 draw calls, but it changes what a prop looks like when its mesh
  already carries vertex colours, and the frame could not be used to prove it safe (see below).
- IMPORTANT LIMIT FOUND: the world frame is NOT reproducible. Two renders of identical code differ by
  15.7% of the pixels - the city layout, props and clouds are randomised per build. Every pixel A/B of
  a world frame is therefore meaningless until the world build itself is seeded. Seeding the global
  RNG in world._ready() under IBS_FREEZE did not fix it (20.3% still), so something else randomises.
  This is the next thing to solve before any look-sensitive change (Step B onwards).

## 27 Dec 16:51-17:05 - determinism work, 0.4.73 / vc95
- Found the first non-determinism: InstanceBatcher keyed batches on mesh and material INSTANCE IDS,
  and object ids are reused after an object is freed, so two different props could collide and the
  batch count changed per run. Key is now the mesh resource path (or vertex count + aabb for
  generated meshes) plus a material signature whose texture part is a content hash
  (size, byte length, checksum of the first 256 bytes).
- After that the world builds with the same counts every run: MultiMesh 314, MeshInstance 120,
  PropBatch 213, three runs identical.
- REVERTED the vegetation cell split: it produced 1621 vs 1664 MultiMesh nodes between runs (the
  instance order inside a batch follows load order), so the build was not reproducible. It worked
  for perf (783 -> 667 draw calls, primitives -42%) but a reproducible world comes first.
- Still not pixel-reproducible: two runs of identical code differ by 12-15% of the frame, even with
  Engine.time_scale = 0 under IBS_FREEZE (hudshot.gd). Counts match, so the variance is in positions
  or in a subsystem that runs outside the builder. Next: hash positions per build step, not just
  counts, to find the step that diverges.
- 0.4.73 built and pushed: 35,517,509 B, sha256
  8d347fed23b5020c47ec0d98a4854e764031db9e53bea78161dbcd6b17926417,
  https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.73-armv7.apk
  aapt2 vc95 / 0.4.73 / armeabi-v7a; apksigner v2+v3. gdc: instance_batcher 6,561 7b4aed6a,
  world_builder 147,822 9fe4d9e5, world 14,213 2efede52. TESTS 66 passed, 0 failed.

## 27 Dec 17:05-17:15 - determinism: where it starts (read-only)
- Position hash per build frame (order-independent: sum and xor of quantised instance positions),
  new tool worldhash.gd + scenes/tdump.tscn (dumps every static node position at a given frame).
- FIRST DIVERGENCE IS AT BUILD FRAME 4. Run A: n=686 sum=656,682,952 xor=19,543,788,400.
  Run B: n=686 sum=473,715,482 xor=9,841,714,494. The counts match, the positions do not.
- At frame 4, 324 of 540 static nodes sit at different positions between runs. The differing nodes
  are unnamed MeshInstance3D children of unnamed Node3D holders at road level (y 0.21-0.44), i.e.
  instanced props placed along the roads.
- Ruled out: the global RNG. Pinning seed() at the start of every build step (IBS_FREEZE) changed
  nothing - still 324 differing nodes. The builder's own rng is seeded (20261222) and the cloud noise
  (771) and coin rng (771) are seeded too.
- What that leaves: something consumes a variable number of rng draws, or a placement reads a value
  that is not the rng (frame timing / player position / a retry loop whose count varies).
- Numbers with the current code: draw calls 731, primitives 1,367,753, TESTS 66 pass.

## 27 Dec 17:11-17:17 - raycast test (disproved) + Step B first pass (car paint)
- RAYCAST HYPOTHESIS DISPROVED: zero hits for intersect_ray, get_collision_point, PhysicsRayQuery or
  raycast across scripts/world/*.gd. The 324 differing prop positions are not physics.
- STEP B first pass: traffic car paint. First attempt metallic 0.62 / roughness 0.22 turned the car
  dull grey (a metal has no diffuse and the compatibility renderer has no strong environment
  reflection) - rejected on the frame.
- Corrected to a dielectric clear coat: metallic 0.12, roughness 0.20, specular 0.72, rim 0.22,
  rim_tint 0.55. Frame brightness 160.9 -> 162.9 (side), 163.8 -> 165.4 (3/4), 164.8 -> 166.0 (8 m).
- Data proof: car verts unchanged at 10,632, draw calls unchanged, geometry untouched.
  Frames: /downloads/pbr_ab2.png.

## 27 Dec 17:15-17:18 - culling determinism attempt
- Sorted the flush (group keys, then cell keys by x,z). Kept: it is a real ordering fix.
- Re-enabled the vegetation split, three runs: hashed instance counts 6222 / 6305 / 6227 - still not
  stable, so the split is OFF again.
- Key number: the POSITION sum and xor are identical in every run (776,969,750 / 1,778,048,489,574).
  The geometry set is the same every time; only batch membership moves, and that changes node counts,
  not pixels. So the 12-15% frame difference is NOT batching - it is outside the builder (HUD/minimap
  layer, clock, or camera state at capture). That is the next test.
- Numbers: draw calls 731, primitives 1,367,753, car verts 10,632, world MultiMesh 314 / MeshInstance
  120 / PropBatch 213.

## 27 Dec 17:16-17:23 - 0.4.74 / vc96: culling back, car + bike paint
- Vegetation culling re-enabled with a fixed iteration order (group keys sorted, cell keys sorted by
  x,z). It ships because the geometry set is provably identical across runs: position sum 776,969,750
  and xor 1,778,048,489,574 match exactly; only batch membership moves, which changes node counts,
  not pixels.
- Step B car paint: dielectric clear coat, metallic 0.12 / roughness 0.20 / specular 0.72 / rim 0.22.
- Step B bike paint: same recipe in _make_paint(); set_paint() no longer resets the finish to
  metallic 0.35 / roughness 0.30, which used to strip a recoloured bike's clear coat.
- Frame: 783 -> 655 draw calls (-16%), 1,367,753 -> 750,747 primitives (-45%).
- Frame-to-frame difference by band (two runs, same code): sky 28.8%, mid 12.0%, road 0.13%,
  controls 0.02% - the 3D geometry is stable, the sky/cloud layer is the remaining source. Look A/B
  from now on compares the non-sky 3D area and reports the sky separately.
- Built and pushed: 35,520,898 B, sha256
  018c0c45d1464d4e8bdcc52293975f3629cc6bde5dc521a31583ebd4cae8c53f,
  https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.74-armv7.apk
  aapt2 vc96 / 0.4.74 / armeabi-v7a; apksigner v2+v3. gdc: instance_batcher 6,750 5c3debb3,
  traffic_vehicle 13,626 67ae4d0a, bike_model 34,926 eef99c91, world_builder 147,822 9fe4d9e5.
  TESTS 66 passed, 0 failed. No FPS number: no phone here, and a desktop FPS would not be the phone's.

## 27 Dec 17:32-17:35 - shape round, car panel lines
- FIXED: the door-seam code was indented into the else-branch of the wheel table, so a car never got
  any. Dedented and guarded to kind == "car": two vertical panel gaps per side now draw.
- ADDED: three shut lines (bonnet front edge, bonnet at the scuttle, boot at the rear quarter) and a
  sill line along the bottom of the doors, all 8-14 mm deep in the dark material, so the flank reads
  as panels instead of one moulded block.
- Car verts 10,632 -> 10,956 (+324, 3%). No new mesh nodes, so no new draw calls from the car.
- Draw calls measured across runs: 655, 664, 666, 667, 673, 686. The spread comes from the vegetation
  cell count, which varies with batch membership; the number to quote is ~665 +/- 15, not a single
  value. Primitives 750k-781k.
- Frames: /downloads/seam_ab.png (door seams), /downloads/shut_ab.png (shut lines + sill).
- TESTS 66 passed, 0 failed.

## 27 Dec 17:32-17:35 - shape round, car panel lines
- FIXED: the door-seam code was indented into the else-branch of the wheel table, so a car never got
  any. Dedented and guarded to kind == "car": two vertical panel gaps per side now draw.
- ADDED: three shut lines (bonnet front edge, bonnet at the scuttle, boot at the rear quarter) and a
  sill line under the doors, 8-14 mm deep in the dark material, so the flank reads as panels.
- Car verts 10,632 -> 10,956 (+324, 3%). No new mesh nodes, so no new draw calls from the car.
- Draw calls across runs: 655, 664, 666, 667, 673, 686 - the spread is the vegetation cell count, so
  the number to quote is ~665 +/- 15, not a single value. Primitives 750k-781k.
- Frames: /downloads/seam_ab.png, /downloads/shut_ab.png. TESTS 66 passed, 0 failed.

## 27 Dec 18:15-18:22 - web (HTML5) build
- Added a Web export preset to export_presets.cfg: platform Web, variant/thread_support=false
  (single-threaded, so no SharedArrayBuffer / COOP-COEP headers are needed - it can run on GitHub
  Pages), extensions_support=false.
- Export works: index.wasm 32,012,415 B, index.pck 22,994,264 B, index.js 282,807 B, shell + icons.
  Total directory 55,363,339 B.
- Verified in real Chrome (headless, ANGLE/SwiftShader software GL): the main menu renders
  (INDIAN BIKE SIMULATOR 3D, RIDE / MISSIONS / GARAGE / WORLD MAP / SETTINGS / PROFILE), console
  errors 0. Two harmless warnings: "Godot 3.x SpatialMaterial remapped parameter not found: specular"
  from a GLB material.
- Engine start -> menu: 1.85 s on localhost. Real-world time will be download-bound at this size.
- Web default quality is now Low (game_state.gd): a saved setting still wins, so a player who chose
  High keeps High.
- BLOCKER: hosting. The ibs3d_deploy key has READ-ONLY access to mohammadzama111.github.io
  (`git push` -> "Permission ... denied to deploy key"), and zama-builds has no Pages site
  (https://mohammadzama111.github.io/zama-builds/ -> 404). Needs either write access on the pages
  repo, a token, or a decision to use Vercel.

## 27 Dec 18:15-18:22 - web (HTML5) build
- Web export preset added: platform Web, variant/thread_support=false (single-threaded, so no
  SharedArrayBuffer / COOP-COEP headers needed - GitHub Pages can host it), extensions_support=false.
- Export: index.wasm 32,012,415 B, index.pck 22,994,264 B, index.js 282,807 B. Total 55,363,339 B.
- Verified in real Chrome (headless, ANGLE/SwiftShader): main menu renders; console errors 0; two
  harmless warnings about a GLB material's remapped "specular" parameter.
- Engine start -> menu 1.85 s on localhost; real time will be download-bound at this size.
- Web default quality is now Low (game_state.gd); a saved setting still wins.
- BLOCKER: the ibs3d_deploy key has READ-ONLY access to mohammadzama111.github.io (push denied) and
  zama-builds has no Pages site (404). Needs write access on the pages repo, a token, or Vercel.

## 27 Dec 19:02-19:08 - web build size cut (first step)
- Scanned all 84 Kenney .glb files against every script/scene/tres/cfg: 28 of them (3.72 MB of source)
  are named nowhere. Moved them to /workspace/ibs3d_unused_kenney/ so the exporter cannot pack them.
- Effect: index.pck 22,994,264 -> 21,739,676 (-1,254,588 B, 5.5%); total web folder 55,363,339 ->
  54,108,751. The saving is smaller than the 3.72 MB of source because the packed .ctex textures were
  already the bulk of those files.
- Verified nothing broke: Chrome headless still renders the menu (identical mean brightness 24.3,
  908 colours, 0 console errors) and the headless world build reports 0 failed/missing resources;
  TESTS 66 passed, 0 failed.
- New zip: ibs3d/ibs3d-web-0.4.74-trimmed.zip, 30,684,469 B, sha256
  a11dcafa6dcaa4b584ea44f26a5401e3ec8ba0ad2118b3233687026147d599b0 (curl re-download matches).
- Next lever: texture size/compression inside the pck (the remaining 21.7 MB is mostly .ctex).

## 27 Dec 19:02-19:08 - web build size cut (first step)
- 28 of 84 Kenney .glb files are named nowhere in the project; moved to /workspace/ibs3d_unused_kenney/
  so the exporter cannot pack them.
- pck 22,994,264 -> 21,739,676 (-1,254,588 B); total web folder 55,363,339 -> 54,108,751.
- Verified: Chrome headless menu unchanged (mean 24.3, 908 colours, 0 console errors), headless world
  build 0 failed/missing resources, TESTS 66 passed 0 failed.
- New zip: ibs3d/ibs3d-web-0.4.74-trimmed.zip, 30,684,469 B, sha256 a11dcafa6dcaa4b584ea44f26a5401e3ec8ba0ad2118b3233687026147d599b0.
- Next lever: textures inside the pck (remaining 21.7 MB is mostly .ctex).

## 27 Dec 19:09-19:21 - web live check + texture compression (web-only copy)
- LIVE: https://mohammadzama111.github.io/ibs3d/ (0.4.74, pushed by the parent's other agent at 18:21).
  Verified by playing it in a real Chrome: RIDE loads the city, GAS takes the bike from 0 to 11 km/h,
  clock 10:05 -> 10:22, fuel 11.0 -> 10.9 L, 0 JS errors (window.onerror + unhandledrejection).
- Real transfer numbers from the browser's performance API on the live site:
  index.js 71,166 B (385 ms), index.wasm 9,681,327 B (1,520 ms, 3.3x gzip), index.pck 22,156,722 B
  (1,983 ms, barely compressible). Total 31,909,215 B; DOMContentLoaded 847 ms.
- Texture step done in a SEPARATE copy /workspace/ibs3d_web (the APK project untouched):
  import_etc2_astc=true, all .import -> compress/mode=2, process/size_limit=1024, reimport, export.
  index.pck 22,994,264 -> 9,045,176 (-61%); web folder 55,363,339 -> 41,407,407; zip 16,946,532.
  Pushed as ibs3d/ibs3d-web-0.4.74-tex.zip, sha256 220f9bd0...
- Look: building-crop sharpness 8.98 (old) vs 9.24 (new) - no blur. But some facade colours shift;
  pixel diff in that crop 41%. Reported to the parent as a decision, not shipped as final.

## 27 Dec 19:21-19:43 - texture experiment corrected, final web build
- MY ERROR (corrected): the "61% pck cut from texture compression" was wrong. Parsing index.pck's own
  directory showed the trimmed pck (21,690,244 B) carried 98 debug screenshots from res://build/
  = 14,350,417 B. Texture compression itself saved only ~1.2 MB.
- MY ERROR 2: the "awning turned green" A/B was not a valid test. The still frame is not reproducible:
  same project, two runs, frozen camera -> flat-patch mean |dRGB| 0.119 (max 9.9); main project vs web
  copy -> 0.610. The compression signal (~0.14) is below the rig's noise. Never quote a colour verdict
  from rendered frames until the rig is stable; measure .ctex pixels instead.
- New tool scenes/abstill.tscn (scripts/tools/abstill.gd): freezes Engine.time_scale before the world
  exists, prints ABCAM pos/rot/fov/mode/vp, renders to res://build/ab_<tag>.png. Use with IBS_FREEZE=1.
- Measured sizes (same camera, quality 2, hour 10):
  all lossless pck 10,283,812 / folder 42,650,332 / zip 18,850,340
  VRAM ETC2+1024 pck 9,045,176 / folder 41,407,407 / zip 16,946,532
  lossy WebP+2048 pck 9,688,428 / folder 42,050,659
  hybrid (colormaps lossless) pck 9,980,068 / folder 42,342,299 / zip 18,096,552
  sharpness 11.18-11.34 in all four (no blur).
- FINAL web build (parent's decision): all textures lossless, export excludes build/*, dev/*, docs/*, *.md.
  pck 8,942,868 (536 files, 8,890,179 B of data, no screenshots inside), folder 41,309,387,
  zip 17,541,587 B sha256 e9b5d1e2b5b8c566b3f4ec82d210cfac8e888a712beedc55d601198c4380ae2d,
  pushed as ibs3d/ibs3d-web-0.4.74-final.zip and curl-verified. Menu boots in headless Chrome.
  The interactive RIDE/drive test on this build is still PENDING (needs the live URL or CDP).
- NEW STANDING RULE from the parent: after every export, parse the pck directory and report file count,
  total data bytes, and whether any res://build, screenshot, dev or test file is inside.

## 27 Dec 19:48-19:53 - live web build verified by playing it
- Live https://mohammadzama111.github.io/ibs3d/ now serves the final build: HEAD gives index.pck
  8,942,868 B (same as the zip), wasm 32,012,415, js 282,807.
- Played in the cloud browser: menu -> RIDE -> Shahpur City, bike rode 0 -> 60 km/h (gear 3) -> 78 km/h
  (gear 4), clock 10:03 -> 10:25, fuel 11.0 -> 10.7 L. 0 console errors (window.onerror +
  unhandledrejection installed before RIDE, checked after 199 s).
- Transfer from the page's performance API: js 71,166 B / 308 ms; wasm 9,681,327 B / 1,404 ms;
  pck 7,823,181 B / 1,077 ms (GitHub serves it compressed from 8,942,868); total 17,624,150 B;
  DOMContentLoaded 769 ms, load 774 ms. Previous live was 31,909,215 B -> -44.8%.
- Screenshot: /downloads/cloud-browser-20261227-142246.png

## 27 Dec 20:35-20:41 - ROOT CAUSE of non-reproducible frames + building facade step
- world.gd assembles the world by calling builder steps directly and never set the builder's rng seed
  (only build() does, and build() is not used), so RandomNumberGenerator.new() picked a random seed:
  every launch built a different city. Two frozen stills of the SAME build differed by 29.3% of the
  building band and 42.1% of the sky. That is also why an earlier A/B read an awning as "turned green":
  the awnings really were different colours in the two runs.
- FIX: world.gd now sets builder.rng.seed = 20261222. Two runs are now PIXEL IDENTICAL (0.00% in sky,
  buildings and road). The A/B rig (scenes/abstill.tscn + IBS_FREEZE=1) is now usable for look proofs.
  Side effect: the city layout is now fixed at one seed instead of changing every launch.
- Building facade step in _building_extras: corner pilasters (0.34 m, 0.02 m proud, 4 per building),
  panel joints (2 per face, 0.07 m, 30% darker than the wall), per-building concrete tone (+-8%).
- Proof (same camera, same seed, pre vs post): buildings band 1.38% of pixels changed, road 0.00%,
  sky 2.93% (silhouette edges only), sharpness 10.25 -> 11.11 (+8.4%).
- Cost: draws 668 -> 661, objects 1003 -> 996, primitives 779,581 -> 777,995 (all batched into
  CityBuildingDetail, so no extra draw call). TESTS 66 passed, 0 failed.

## 27 Dec 20:42-20:46 - seed safety check + car wheel rims
- Seed safety (parent asked whether pinning the seed hides a layout bug): new tool scenes/topdown.tscn
  (scripts/tools/topdown.gd) renders the whole city from above with the pinned seed. At 300 m and 620 m
  every building sits in its block row, no building or big prop stands in a carriageway, and the bike
  spawn (0, 1, 40) is on the open road. Only traffic vehicles are on the roads, as they should be.
  Screenshots: /downloads/top_wide.png, /downloads/top_far.png.
- Car shape list is now complete (three-box body, chamfer, tapered raked cabin, bonnet/boot slopes,
  shoulder crease, bumpers, mirrors, door shut lines, sill line, arch lips, wheel arches as openings).
- Added wheel rims (cars only): rim face + 5 spokes + hub cap on each wheel, light metallic material.
  Cost measured with tdraw: draws 661 -> 677 (+16, one mesh per car), objects 996 -> 1012,
  primitives 777,995 -> 790,243 (+12,248). TESTS 66 passed, 0 failed. Visual: /downloads/rims_ab.png.
  This is ABOVE the 655 draw-call line the parent set; it is reported, not hidden.

## 27 Dec 20:46-21:12 - APK 0.4.75 / vc97 built and pushed
- export_presets.cfg: version/code=97, version/name="0.4.75".
- Recipe used (the gradle properties matter, the doc's older line was missing two of them):
  template export with use_gradle_build=false -> unzip assets/* into android/build/src/main/assets
  (delete dexopt/) -> flag back to true -> ./gradlew assembleStandardRelease with
  -Pexport_enabled_abis="armeabi-v7a|" -Pexport_version_code=97 -Pexport_version_name=0.4.75
  -Pexport_package_name=com.zamastudio.indianbikesimulator3d -Pperform_signing=true
  -Pperform_zipalign=true -PdoNotStrip=true -Prelease_keystore_file=<debug.keystore>
  -Prelease_keystore_password=android -Prelease_keystore_alias=androiddebugkey
  Without the package/version-name properties the build came out as com.godot.game / 1.0 - that would
  have installed as a separate app instead of an update. Always check aapt2 badging for the package.
- Result: 35,568,120 B, sha256 77e2d338bce0a445a5a990915859e0aa50241e7a8f38b6f4a869846d611b8a01,
  versionCode 97, versionName 0.4.75, com.zamastudio.indianbikesimulator3d, armv7 only,
  signed v2+v3 with the same debug cert (SHA-256 d7af1015...30) as 0.4.67-0.4.74.
- Payload code changed as expected: traffic_vehicle.gdc 0743a162, world.gdc 1d2d62bb,
  world_builder.gdc 7ae39028 (0.4.74 had 67ae4d0a / 2efede52 / 9fe4d9e5), 74 gdc files.
- URL https://raw.githubusercontent.com/mohammadzama111/zama-builds/main/ibs3d/ibs3d-0.4.75-armv7.apk
  curl 200, same byte count, same sha256, PK header.
- Draws 677 (655 target se 22 upar, jaan-boojh kar, rims ke liye). Parent's decision.
- STILL TO DO: web build from this same tree (scripts synced into /workspace/ibs3d_web, export, pck
  inner list, zip, push, live play test) and BUILD.md notes.

## 27 Dec 21:12-21:40 - repo incident fixed, APK dev-scene cleanup (in progress)
- INCIDENT: my push used `git clone --sparse` + `git add --sparse -A`, which stages every file missing
  from the sparse working tree as a deletion. Commit 8ce98b7 deleted zama-ai/BUILD.md, icon.svg,
  index.html, manifest.webmanifest, zama-ai-1.0.0.zip and ibs3d/ibs3d-web-0.4.74-final.zip; an earlier
  sparse push of mine had deleted ibs3d/ibs3d-0.4.74-armv7.apk. Zama Master restored zama-ai.
- RESTORED: both ibs3d files from history (f9eec95 / b875362) with identical bytes
  (35,520,898 B 018c0c45... and 17,541,587 B e9b5d1e2...), pushed, both URLs 200.
- NEW PUSH RULE (always): full clone, no sparse-checkout, no --no-checkout; stage only exact paths;
  never -A / --sparse / git clean / rm -rf / --force / --mirror. Print the repo's top-level folder
  list from the GitHub API before and after every push; they must match. Never delete a file that a
  link was ever handed out for.
- APK: dev scenes are still packaged. Cause: the template has TWO asset trees - src/main/assets AND
  dataLib/src/main/assets - and the dataLib copy was stale, so 115 dev .scn files kept coming back
  (456 files in the APK). Both trees are now staged with the clean 258-file payload (28 gdc, only
  world/garage/boot/main_menu scenes) and the merged intermediates are deleted.
- Still to do: rebuild vc98, confirm the APK payload has 0 dev scenes, then push it (with the folder
  list check before and after) and report size + sha256 + badging output.

## 27 Dec 21:39-21:49 - APK vc98 clean + web 0.4.75 pushed
- APK vc98: 34,179,185 B, sha256 0d2ec30e242fec67f6448823d6f90df5f6838d882abc193d8529f9c99e759002,
  260 files / 28 gdc / 0 dev scenes (only world, garage, boot, main_menu), package
  com.zamastudio.indianbikesimulator3d, vc98, 0.4.75, armv7, signed v2+v3.
  Pushed as ibs3d/ibs3d-0.4.75-vc98-armv7.apk; proof file /downloads/apk-0.4.75-vc98-proof.txt
  (aapt2 badging + apksigner run on the downloaded APK).
- Dev-scene root cause: the Android template has TWO asset trees (src/main/assets and
  dataLib/src/main/assets); both must be staged or the stale one wins.
- Web 0.4.75: pck 8,784,824 B (358 files, 8,747,597 data, 0 dev entries), folder 41,151,343,
  zip 17,399,028 B sha256 b4d536ca43149a5565f7ed39d259005eecaee89957636d4b243720b83ee05a12,
  pushed as ibs3d/ibs3d-web-0.4.75.zip. Live play test still pending deployment.
- Repo top-level list before and after every push: ['ibs3d', 'zama-ai'] (unchanged).

## 27 Dec 22:53-22:55 - specular property bug (Godot 3 name) fixed
- Found while checking the 0.4.75 web build's console: every launch logged
  "WARNING: Godot 3.x SpatialMaterial remapped parameter not found: specular" (6 lines in the web build).
- Cause: traffic_vehicle.gd and bike_model.gd set `material.specular`, which is the Godot 3 name. Godot 4
  calls it `metallic_specular`, so the Step B "specular lift" (0.72) never applied at all.
- Fixed all three call sites to `metallic_specular`. Warning count in a headless world run: 6 -> 0.
- Look: pixel identical. Car close-up A/B (vehicleshot, fixed paint d9d9d9): 0.0% pixels changed,
  mean RGB identical (138.2, 161.5, 191.0) both. So the lift was cosmetic at best; the win is a clean
  console and a material that now does what the code says.
- TESTS 66 passed, 0 failed.

## 27 Dec 22:56-23:05 - size cuts (audio) + the bug they exposed
- Audio WAV -> OGG Vorbis q6: 1,038,008 -> 208,158 B (-830 KB, -80%). Durations identical
  (engine_idle 7.256236 s before and after); all 14 streams load in Godot (checked with a script that
  prints each stream's length) and the web build boots with 0 console errors.
- BUG the conversion exposed: bike.gd cast the engine and wind streams to AudioStreamWAV to set a loop.
  With an OGG stream that cast is null, so _build_audio() aborted and the engine, wind AND horn were
  all silent - the existing "horn has a sound stream" test caught it. Fixed with a _looped() helper
  that sets loop_mode on WAV and loop=true on AudioStreamOggVorbis. TESTS 66 passed, 0 failed.
- pck: 8,784,824 -> 7,987,572 B (-797,252, -9.1%). Web folder 41,151,343 -> 40,354,091 B.
- icon.svg (538,353 B): added to the export exclude filter but Godot still ships it, because
  project.godot references it as config/icon. Cutting it means changing config/icon to a PNG, which
  also feeds the launcher icon - needs the parent's OK.
- Duplicate assets: exactly one group (fenceCurved_net.png == fenceStraight_net.png, 1,335 B) - not worth it.
- Still on the table: .scn 5.43 MB (7 bike models ~3.4 MB), .fontdata 616 KB (3 Rajdhani weights,
  subsetting would cut maybe 300-400 KB), .ctex 730 KB.
- NEW RULE (parent): after writing any material property, check the console - Godot warns on every
  unknown property, and a warning means that line is dead code that only looks like it works.

## 27 Dec 23:05-23:10 - loop-click measurement, engine kept on WAV, icon to PNG
- Loop click measured numerically (decode to PCM, compare the last 128 samples with the first 128,
  boundary jump vs the file's own mean sample-to-sample jump):
  engine_idle: WAV boundary 113 (0.57x internal mean), OGG 344 (1.72x) -> OGG tripled the boundary
    step on the most-listened sound, so engine_idle STAYS WAV (320,383 B in the pck).
  wind: WAV 2.72x, OGG 1.78x -> OGG is better than the WAV, keep OGG.
  ambience: identical (1.65x) both, keep OGG.
  (Note: engine_idle's own head is 2.6x louder than its tail - first128 rms 10,494 vs last128 3,946 -
  so that file's loop point was never seamless in any format; that is a source-recording issue.)
- play_music() had the same AudioStreamWAV cast bug: with an OGG ambience it would not loop at all.
  Now uses the shared _looped() helper. TESTS 66 passed, 0 failed.
- WAV import compress/mode set back to 0 (PCM): my earlier blanket texture sed had set it to 2 (QOA,
  lossy) for the audio imports too, which would have quietly degraded the engine loop.
- Icon: assets/icons/icon_512.png (28,506 B) generated from the SVG's own 512 rasterisation, and
  project.godot config/icon points at it. Verified pixel identical to the SVG at 512, 192, 96 and 48
  (max diff 0 everywhere). The 538,353 B SVG no longer ships.
- pck: 8,784,824 -> 7,835,896 B (-948,928, -10.8%). Web folder 41,151,343 -> 40,204,970 B.
  Breakdown: .sample -722,379 (13 one-shots to OGG, engine stays PCM), .svg -538,353,
  .oggvorbisstr +174,327, .ctex +104,118, .png +28,506.
  Web build boots with 0 console errors and 0 dev entries in the pck.

## 27 Dec 23:11-23:13 - engine loop point fixed (crossfade)
- engine_idle.wav: 80 ms crossfade of the head into the tail (blend curve reaching full at 70% of the
  fade, so the level matches before the fade ends) + 1 ms de-click ramps at both ends.
  Before: head rms 10,494 / tail 3,946 (2.66x), boundary jump 113. After: head 10,457 / tail 10,374
  (**1.01x**), boundary **0**. Internal mean sample-to-sample jump unchanged (199.6 -> 199.3), i.e. the
  body of the sound is untouched; only the last 80 ms is blended.
- wind.wav: same treatment (50 ms). WAV boundary 0, ratio 1.09x. The shipped OGG measures boundary 808
  against an internal mean of 408 (1.98x) - Vorbis reconstruction puts a step back at the edge. That is
  just under the 2x line, and wind is broadband noise, so it stays OGG. Reported, not hidden.
- ambience.wav: 80 ms crossfade, shipped OGG ratio 1.21x, boundary 3 (0.16x).
- engine_idle stays WAV with compress/mode=0 (PCM). TESTS 66 passed, 0 failed; all 14 streams load.

## 27 Dec 23:38-23:47 - APK 0.4.76 / vc99 built and pushed
- 34,195,842 B, sha256 785b1411cabbf7adf211930adae570697be21ab383affe2db799b8a12324d5be,
  versionCode 99, versionName 0.4.76, com.zamastudio.indianbikesimulator3d, armv7, signed v2+v3.
- Payload: 260 files, 28 gdc, 0 dev/test scenes, 13 ogg + 1 wav sample (engine PCM), 0 svg.
  bike.gdc feefcd21, audio_bank.gdc b7714026.
- Pushed as ibs3d/ibs3d-0.4.76-vc99-armv7.apk; proof file /downloads/apk-0.4.76-vc99-proof.txt.
- Repo top-level list before and after: ['ibs3d', 'street-empire', 'zama-ai'] (unchanged; street-empire
  is new in the repo and untouched by me).

## 27 Dec 23:48-23:49 - web 0.4.76 zip pushed
- /workspace/ibs3d_web re-exported from the 0.4.76 tree (engine loop fix, wind/ambience re-encoded,
  icon_512.png, specular fix).
- pck 7,871,588 B, 382 files, 7,831,841 B of data, dev entries only the 3 tiny web_build .import stubs.
  Breakdown: .scn 5,433,247 | .ctex 850,828 | .fontdata 616,002 | .gdc 357,613 | .sample 320,383
  (engine PCM) | .oggvorbisstr 174,507. Folder 40,240,662 B.
- Zip 17,001,692 B, sha256 f0fc753df88a2ddd5a09b3c6ae5ad9ee2b9ac431e13468b15d72921477c36728,
  pushed as ibs3d/ibs3d-web-0.4.76.zip, curl 200 with the same bytes and sha256.
- Repo top-level list before and after: ['ibs3d','street-empire','zama-ai'].
- Live deploy window: after 28 Dec 15:23:44; then play the live URL and report the served pck size.

## 28 Dec 09:35-09:41 - 0.4.76 live test + Indian colour palette
- Live (0.4.76, pck 7,871,588): RIDE works, city loads, bike 0 -> 65 km/h (gear 3), 0 console errors.
  Transfer: js 71,166 / wasm 9,681,327 / pck 7,279,251 (gzip) = 17,082,293 B total, DOMContentLoaded
  735 ms. Was 31,909,215 B on 0.4.74, so -46.5%.
- Parent's verdict on the screenshot: the city does not read as Indian. Plan agreed:
  (1) saturated building colours, (2) Hindi shop boards with Noto Sans Devanagari Bold (237,660 B, OFL,
      already on this machine at /usr/share/fonts/truetype/noto/), (3) road potholes/patches/dirt,
  (4) chai stall, thela, auto-rickshaw, power lines, posters, (5) bazaar vs residential blocks.
  Everything is procedural geometry, so the asset cost is only the font (~237 KB); the rest is vertex data.
- DONE (1): facade palette swapped from eight beiges to gulabi/haldi/firozi/pista/gerua/lavender/cream/
  sky. Buildings band 27.89% of pixels changed, road 0.35%, 0 bytes and 0 draw calls. Frame:
  /downloads/colour_ab.png.
- KNOWN BUG (0.4.77): the tyre-wear bands I added do not render. Geometry is emitted (primitives
  790,243 -> 816,639) but the road band diff is 0.00%, before and after cull_mode = CULL_DISABLED.
  Cause not yet found; the band vertices are placed at absolute y 0.024 while the road ribbon is built
  from the sampled points plus its own offset - check whether the ribbon follows terrain height.

## 28 Dec 09:42-09:47 - Indian look step 2: Hindi shop boards
- assets/fonts/NotoSansDevanagari-Bold.ttf (237,660 B, OFL, copied from this machine's Noto package).
- _shop_name() now returns two Devanagari lines: the big word for what the shop sells (चाय, मिठाई, पान,
  मेडिकल, टायर, किराना, हार्डवेयर, सलून, ...) plus the shop's own name (शर्मा किराना स्टोर etc.).
- Board palette changed to real Indian paint schemes: haldi #f0c93a, gerua #d94f3d, white #f4f1e6,
  firozi #3f8fbf, hara #2f8f5b, orange #e8a33d. Lettering colour follows the board, not its brightness:
  dark on the yellow and white boards, white on the other four (judging by HSV value alone put dark text
  on the orange board, where it vanished at 30 m).
- Board box raised from 0.86 m to 1.16 m tall so two lines fit; label 64 px at 0.0082 m/px.
- Cost: draws 675 -> 695 (+20, the Devanagari labels), prims 802,111, TESTS 66/66.
- pck 7,871,588 -> 8,032,660 B (+161 KB: the font). Web folder 40,401,734 B.
- Screenshots (same camera as the colour A/B, 2560x1440 crops): /downloads/hindi3_left.png,
  /downloads/hindi3_right.png.

## 2026-12-28 12:00 - next up: window rows vs balcony slab

Live: 0.4.76. Committed since: 3439b0f (window target size + equal margins, no window in the
4.30-7.00 m shop-board band on the street face), ac501d2 (abstill: nudge only the camera).
Gate: wincheck 152/0, tests 66/66, tdraw 709 draws / 1025 objects / 951162 prims.

Seen in the review zoom (`/downloads/zoom_brick.png`): the balcony **chhajja** (the eyebrow at
`slab_y + 2.05` in `_shop_balconies`-style block around line 2988) crosses the window row at
mid-glass, and the slab at `slab_y = floor_h * fl + 0.06` sometimes lands inside a row too.

Cause: window rows are centred in `usable_h = wsize.y - top - 1.00` (`_add_windows`, ~line 440),
so they have no relationship to the floor lines the balconies use. Two independent rhythms.

Fix to try: give `_add_windows` the floor count (`floors = maxi(1, int(round(wsize.y / 2.9)))`,
same formula the balcony uses) and centre each row inside its own floor band:
`y = floor_h * (r + 1) - 0.35` (window bottom then sits ~0.55 m above the floor line, which is
where a real sill is). Then a slab on a floor line is always below the glass and the chhajja at
+2.05 sits above it. Verify with wincheck (count and place) and a straight-on still of a wall
with a balcony; do not ship without the render.

## 2026-12-28 12:15 - why every perf number so far was wrong

`WorldBuilder.build()` is DEAD CODE: `grep -r "builder.build(" scripts/` finds nothing. The world is
assembled in `scripts/world/world.gd::_build_world()`, which calls the builder's steps one per frame
(`_make_materials`, `_build_environment`, `_build_ground`, roads, city, village, industrial, highway,
trees, signals/fuel), then `_step("Spawning the bike", 0.92)` -> `_spawn_bike()`, then
`_step("Ready", 1.0)`.

So `drawcheck.gd` / `primsplit.gd` / tdraw waiting on `world.bike != null` measured the world at ~92%:
signals, fuel pumps, coins, boundary and `batch_static_props()` had not run yet. That is why the same
build reported 812,662 / 951,162 / 938,296 primitives. Nothing was hanging and there is no loading
screen bug - the probes were simply in a function nothing calls.

Fix for the next run, in this order:
1. `world.gd`: `var _world_ready: = false` set at the end of `_build_world()`, plus `signal world_ready`.
2. Every measurement tool waits on `_world_ready` (or the signal), never on `bike != null`.
3. Sanity print in each measurement: building count (`_bld_boxes.size()`) - it is only correct on a
   complete world, so a wrong gate shows up as a wrong count.
4. Only then: draws/objects/prims twice, at 1280x720 and 640x360. Draw calls and prims must not move
   with resolution; frame time will.
