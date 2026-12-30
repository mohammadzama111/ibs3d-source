
## The grey triangular wedge is the mountain (and the exhaust puff is now visible)

Wedge: IBS_HIDE A/B on the fxshot camera at the village lane. Hiding "Boundary" left it in place
(6,748 px changed elsewhere, wedge still there). Hiding "Mountain" removed it (16,089 px changed, the
grey triangle gone from the horizon). So the thing standing from the horizon to the ground left of the
trees is the mountain mesh, not a render artifact and not the world boundary. It renders as one flat grey
face from that angle; why it has no tone there is its own job, not the particle step's.

Exhaust puff: an exhaust-only proof hook (`IBS_FXEXH=1`, one restart, no dust) so the puff can be judged
alone. At 10 particles, 0.42 quads and alpha 0.30 it was 57 px - invisible. At 14 particles, 0.62 quads,
alpha 0.42 and velocity 0.5-1.1 it is 258 px (max 175) and reads as a small light puff under the rear of
the bike at idle.

## Dust, final tuning (step E)

Last pass on the dust look, the parent's two notes:
- The puffs marched in a straight, evenly spaced line because a wide `spread` alone still fires every
  particle down the same road axis. `angular_velocity -40..40` and `linear_accel 0..1.2` on top of
  `spread = 58` makes them wander and drift apart.
- The colour was still too bright to read as soil: (0.88,0.87,0.84) looked like a lamp. Now
  (0.74,0.73,0.70,0.50), and the size range widened to 0.45-3.4 so no two puffs are the same size.

Verified on both surfaces with the live capture: on the village dirt lane the puffs read as separate,
drifting shapes, and on the asphalt spawn (fxshot `nodirt` flag) the same dust is clearly visible against
the dark road - which settles the earlier question: it was colour and `local_coords`, not size.
NOTE: the asphalt capture uses `IBS_FXFORCE=1`, a proof-only hook that bypasses the surface gate; in the
game dust still only emits when `bike.surface == "dirt"`.

LOW 846,567 prim / 499 dc, HIGH 1,727,738 / 740 - unchanged by any of this.

Still unexplained and recorded, not touched: the grey triangular wedge that stands from the horizon to the
ground left of the trees in every fxshot frame from the village lane. I do not know what it is yet.

## Dust reads as puffs now: world-space particles + light colour (step E)

Two things made it a smear, and both were mine:
1. `local_coords = true` made every puff ride along with the bike, so they piled up at the rear wheel and
   smeared into one blur in front of the camera. World space (`local_coords = false`) with the direction
   updated from `bike.global_transform.basis.z` each frame makes each puff stay where the wheel threw it.
2. The dust was the ground's own colour. Airborne dust lifts off and catches the sky, so it is always
   LIGHTER than the soil it came from: colour is now (0.88, 0.87, 0.84, 0.52) with an alpha ramp 0.70 -> 0,
   against a tan lane that is about (0.55, 0.52, 0.36).

Shape: 14 particles (down from 48), lifetime 1.6 s, size 0.7-2.8, spread 30, velocity 0.6-1.6, gravity
0.9. Fewer and bigger reads as separate puffs; many small ones read as fog.

Measured (fxshot, 34 frames at 8 m/s, village lane at -600/280, 800x450): dust frame differs from the
no-dust frame by 7,485 px (max 72). LOW at rest is unchanged: 846,567 prim / 499 dc.

Seen in the same frames, NOT ours to fix yet: a grey triangular wedge standing from the horizon down to
the ground, left of the trees. It is not a building and it looks like a render artifact. Recorded here so
it is not mistaken for a feature in a later screenshot.

## Dust, second pass: real dirt only, and why it still reads as a haze

The fxshot tool was forcing `bike.surface = "dirt"` to get a proof frame, which is why the first dust
frame showed dust on tarmac - the parent caught that, correctly. The tool now raycasts for a genuine dirt
surface (village lanes: `Road_Village_Lanes` at -600, 280; found with the IBS_DIRTFIND probe) and stands
the bike there without touching `surface`.

Look: 48 particles, lifetime 1.2 s, size 0.22-2.1 with a hue jitter and an alpha ramp (0.55 -> 0), emitted
from the rear wheel in the bike's own frame. That is measurably better (11,282 px vs the no-dust frame),
but it STILL reads as one soft haze rather than countable puffs. Next attempt should go the other way:
fewer particles (12-16), larger and more opaque, longer life, and a wider spread, so each puff is its own
shape instead of overlapping into a smear.

Also noted, not fixed (pre-existing, not dust): in the earlier tarmac captures a flat tan band covers the
bottom ~44% of the frame. It does not appear in the village-lane captures, so it is tied to that camera
position (near-plane or a ground plane at that spot) - it needs its own investigation, and any screenshot
taken from there is misleading until it is fixed.

## Live particle capture exists now (step E, effect 1: dust)

`scenes/fxshot.tscn` + `scripts/tools/fxshot.gd` run the world WITHOUT freezing it (abstill sets
time_scale 0, and a frozen world never advances a particle - that is why the still path showed 7 px of a
24-particle emitter). The tool holds a fixed speed, a fixed camera behind the bike, and saves a PNG after
a fixed frame count: `godot --path . scenes/fxshot.tscn -- <tag> <frames> <speed>`, output
`build/fx_<tag>.png`. Use it for every future effect (sparks, water, fire) instead of building a new path.

Dust: one CPUParticles3D on the bike, 40 particles, lifetime 1.1 s, soft 32 px radial texture (a hard quad
reads as a cardboard square - the first attempt covered half the frame with beige squares), colour
(0.68,0.60,0.47,0.34), emitted at the rear wheel, gated on `bike.surface == "dirt"` and
`bike.speed_mps > 1.6` (the parent asked for 1.6-2, not 3: at walking pace the feature must still show).
Exhaust puff: 10 particles every 2 s at idle. Both behind the Settings "Effects" toggle (default on,
`effects: true` in GameState), so a hot or slow phone can switch them off in one tap.

Measured with the live capture, 70 frames at 8 m/s: dust frame differs from the no-dust frame by 13,161 px
(max 26). At rest the emitters cost nothing: LOW 846,567 prim / 499 dc, HIGH 1,727,738 / 740 (before this
work: 846,565 / 499 and 1,727,732 / 740).

## Step D, part 3: a dark roof deck per building (parent picked this over a shader term)

A kit building is ONE mesh, so its roof top face takes the plaster facade and glares white from above.
The kit files are not ours to edit and a kit mesh has no per-face material, so every building gets its own
thin deck slab in one vertex-coloured mesh: `_box_vc(roof_st, Vector3(px, 0.05 + mh - 0.05, pz),
Vector3(foot*0.94, 0.12, foot*0.94), Basis(), Color("#4a4740"))`, finished as `CityRoofDecks` with the
grained `mat_vc`. The parent explicitly chose this over a "darken upward faces" shader term: a hidden
shader change does not show on screen and its side effects turn up later.

Measured: LOW 845,269 -> 846,565 prim (+1,296, +0.15%), dc 498 -> 499; HIGH 1,726,436 -> 1,727,732 / 740.
Street camera day frame changes only 68 px - at 2 m the roofs are not in view, so this is not a street
look change. Aerial camera (0,0,40 from 55 m up): 59,479 px changed, the white roofs are dark decks now.

Learned on the way (worth keeping): `_apply_grain` works on meshes whose local coordinates are metres
(footpath, mat_vc). On unit boxes scaled by their transform (kerb, window trim) local triplanar puts one
tile across the whole box and the grain averages out - and `uv1_world_triplanar` did not change that at
our cameras, because those surfaces are only a few pixels there.

## Step D, part 2: the whole shop level gets the shared grain tile

`mat_vc` paints every vertex-coloured street surface - shop fronts, shutters, bins, stalls, hoarding
panels - and it is the largest single layer in a street frame (183,756 triangles). It had no texture at
all, so all of that read as flat painted paper up close. `_apply_grain(mat_vc, 2.6)` puts the same shared
128 px tile on it: LOW stays 845,269 prim / 498 dc, HIGH stays 1,726,436 / 739, and the day frame changes
75,937 px at a max delta of 20 - tooth, not dirt.

Also tried and REJECTED this run: a grain on `mat_kerb` changed 0 px at the street camera and cost +1 dc
and +1,920 prim (the kerb material stopped merging with what it used to share a batch with), so it was
reverted. Building roofs are kit .glb meshes that currently take the plaster `trim` material - the white
roof the parent saw - and doing them properly needs the kit's roof node names first; a probe was started
and abandoned rather than guessed.

## Step D, part 1: the footpath gets tooth (one shared 128 px grain tile)

The footpath is the largest surface under the camera and it was one flat grey. `_apply_grain()` gives it a
128 px FastNoiseLite grain tile (0.78-0.98 grey, mean 0.88, albedo divided by that mean so the surface
keeps its tone), applied TRIPLANAR because these meshes carry UV (0,0) everywhere - a UV-mapped tile would
come out as a single flat colour. The tile is built once and shared, so the phone cost is one small
texture however many materials use it.

Measured on the street camera: LOW prim 845,269 / dc 498 (before: 847,357 / 502), HIGH 1,726,436 / 739,
day frame 47,026 px changed but max delta only 13 - a fine mottle across the footpath band, which is what
it should be. A first pass at 0.88-0.98 grain was invisible (0 px over the threshold), so the contrast
went to 0.78-0.98.

## A hoarding's printed face is the brand block, and the palette is dark (step C, part 4)

With the glow quad night-only, hoardings read as near-black slabs at noon. Hide tests located the board
precisely: `CityHoardingPanels` changed exactly the board's bbox (x 244-378, y 191-307) and nothing else
in that area - shop fronts changed 1,274 px of a 41,400 px board region, awnings 690, the ghost ink 164,
so none of those was the face. The visible face is the `blocks` box painted `col.srgb_to_linear()`, and
the palette entry for that board is #1f4e79, a navy: bright only while the unshaded glow quad covered it.
Fix: the block is lifted 34% for daylight (`col.lightened(0.34)`); the night glow still uses the unlifted
colour, so the 21:00 frame is 0 px different. Day frame at 13:00 changes 6,220 px, all inside the board.
prim and dc do not move (860,750 / 404 at the bike camera).

## The night pass never ran on a daytime start (step C, part 3)

`_update_facade_emission()` only calls `set_night_facades()` when the clock FLIPS. The game starts at
13:00, so on a fresh load the pass had never run and every night-only layer stayed at its default
visible state: shop-board glow and spill, hoarding glow, lamp pools. The bazaar's signs were lit at
noon. Hiding the shop-board glow alone at 13:00 changed 969 px, and the whole pass applied once changes
25,928 px of the street frame - with 2,088 fewer primitives and 4 fewer draw calls, because those layers
now stop drawing by day. The 21:00 night frame is 0 px different, i.e. nothing that was right got
touched. Fix: `builder.set_night_facades(false)` once at the end of the build.

## Shop fronts are per 60 m cell, so the far ones can stop drawing (reserve, 30 Dec)

`CityShopFronts` was one mesh for the whole city: 183,756 of the 966,133 triangles in a single street
frame, and a single mesh can only be drawn or skipped as a whole, so no distance cull was possible. The
shop builder now keeps one SurfaceTool per 60 m cell (sorted keys, so the node order is the same every
run) and each cell past the first carries `visibility_range_end = 400` with an 80 m margin. `_is_caster()`
matches the shadow whitelist by prefix so per-cell names keep casting shadows.

Measured on the street camera (0, 2.07, 44.4), IBS_NOTRAFFIC=1:
  LOW  prim 966,133 -> 847,357 (-118,776, -12.3%), dc 479 -> 502 (+23), objs 795 -> 818
  HIGH prim 2,141,260 -> 1,728,524 (-412,736, -19.3%), dc 695 -> 743 (+48)
  day frame 1 px different, night frame 1 px different (the same single pixel at every cutoff, so it is
  the cell split itself, not the distance)
The parent's phone reserve is back: LOW sits 134,511 under the 981,868 cap.

Cutoff choice: 200 m lost 24 px where the farthest fronts dropped out; 400 m and 600 m both sit at that
1 px floor, so 400 m is the cheapest of the two. Nothing inside 400 m is ever cut - the owner rides fast
and a shop front appearing out of nothing is worse than the triangles.

## A window's visible surface is the reveal box, not the glass quad (step C, part 2)

`_win_reveal()` places a `_reveal_box` at `half + 0.065` with a 0.02 thickness, so it spans
half+0.055..half+0.075, and `_win_glass()` puts the glass quad at `half + 0.07` - INSIDE that box. The
glass is therefore buried: a magenta probe on `_win_mat` at 21:00 in a 1,280x720 street frame finds only
444 px of it, and `_win_dark_mat` another 202 px, while the panes fill a large part of the frame. That is
why no window ever glowed at night, however the glass material was set (emission_enabled true + energy
3.2 on the very material the batch draws with, and the frame stayed dark).

The fix that works is to light what the eye actually sees: `_reveal_mat` now carries a warm emission
(#ffb877, energy 0.95) that `set_night_facades()` switches on at night and off by day. Measured: night
21:00 frame changes 30,463 px and the panes read as warm lit rooms; the 13:00 day frame is 0 px
different; LOW stays 966,133 prim / 479 dc / 795 objs and HIGH 2,141,260 / 695 / 1011. Energy 2.6 was
tried first and blew the panes to flat white (6,000+ px clipped) - with project-wide glow off there is
no bloom to soften it, so the energy has to stay near 1.

Follow-up worth doing properly: pull the glass quad out to half+0.09 so the pane is real glass in front
of the reveal. That changes the day look, so it needs a before/after frame from the parent's side.

## The night pass was dying on a freed node (step C, part 1)

`set_night_facades()` wrote `pool.visible` on every node in `lamp_pools`, and that array can hold nodes
the world already freed when the light budget is rebuilt. The write threw "Invalid assignment ... on a
base object of type 'previously freed'" EVERY night, which aborted the rest of the function: lamp head
emission, lamp lens emission and the hoarding glow below it never switched on. So the city had no night
lights at all - measured on the 21:00 street frame, a night pass that now completes adds 25,400 drawn
primitives (lamp pools) and 6,390 changed pixels. Guarded with `is_instance_valid`; the day frame at
13:00 is 0 px different and LOW stays 966,133 prim / 479 dc / 795 objs.

Still open from C: the window panes do not glow at night even with `_win_mat.emission_enabled = true` and
energy 3.2 on the exact material the batch draws with (probe: same instance id, em=true, use_colors=false,
15,070 instances, visible). A material swap to a pre-built night twin did not light them either, and the
cached `win_batch` can be a freed node by then, so the batch has to be re-found by material identity.
That is the next C step - do not report windows as lit until a night frame shows them lit.

## Street furniture is painted steel, not flat diffuse (B: PBR materials, step 1)

`mat_steel` (#3f4348, metallic 0.80, roughness 0.40) now carries the traffic-signal poles, and
`mat_lamp_pole` went from metallic 0.0 / roughness 0.7 to 0.55 / 0.45. A pole with albedo only is a
grey stick at any distance; metallic + mid roughness is what lets it pick up the sky along its edge.
Cost is zero: same material class, same batches. Measured on the street camera (0, 2.07, 44.4),
IBS_NOTRAFFIC=1: LOW 966,133 prim / 479 dc / 795 objs and HIGH q2 2,141,260 / 695 / 1011, both
identical to the build before it. Pixel diff against the previous build: 1,445 px, all inside the
pole's bbox (y 240-362, x 436-843) - nothing else in the frame moved.

## Step A (per-instance tint merge) is dropped - do not retry it as written

The merge itself works (LOW dc 479 -> 469, HIGH 695 -> 658) but the street frame is never
pixel-identical: window panes render white (68,756 px). Ruled out by A/B renders, each one still
68,756 px: merge fully off (IBS_NOTINT=1, counts back to HEAD's 972,910/382), `no_tint` on
`_win_mat` / `_win_dark_mat` / `_win_shutter_mat`, excluding code-built meshes from the merge,
`fix_flat_winding`/`check_all_winding` off, and the 73 `.import` churn reverted. HEAD vs HEAD is
0 px, so the measurement is clean and the difference is real. The remaining suspect is the
`flush()` material duplicate (white albedo + `vertex_color_use_as_albedo`) that every non-white
batch took; making `tinted` follow the key did not change the frame, so the cause is still unpinned.
Saved attempts: `build/stepA_ib_flag.gd`, `build/stepA_world_flag.gd`, `build/stepA_wb_flag.gd`.
The crash that looked like a merge bug was `world.gd:134` reading `.visible` on a null `win_batch`
(the lookup compares `material_override == _win_mat`, and a merged batch carries another material).
The `ARRAY_FORMAT_NORMAL` / "Invalid array format" flood is PRE-EXISTING on HEAD: `_ring_face()`
builds a SurfaceTool whose first vertex has no normal, and `batch_static_props()` buckets contain a
non-indexed mesh (`gen|216`). It is noise, it does not stop the build, and it is not ours to fix.

## Debug-only shader uniforms (remove before release)

These exist so a look can be A/B'd in one build instead of by editing shader text at load
(that mistake once produced a silently broken shader and a flat white wall). They default to the
current look, so leaving them in changes nothing - but they must be stripped before a release
build, or someone will change one by accident and the rock will change with no record.

  bevel_nrm    IBS_BEVEL      bevel normal strength, default 0.26
  flat_albedo  IBS_FLATALB=1  replaces the tile albedo with flat grey 0.20 (isolate test)
  rock_spec    IBS_SPEC       SPECULAR, default 0.10
  col_shift    IBS_COLSHIFT   per-column masonry row stagger, default 0.13
  row_amp      IBS_ROWAMP     row drift amplitude, default 2.5

Scene-side probes that are not shader uniforms: IBS_CREST, IBS_BENCH, IBS_LIP=0, IBS_SOILPAINT,
IBS_CUTCAM, IBS_EMISSIVE, IBS_NIGHT.

## Godot trap: vertex colours block normal smoothing

SurfaceTool.index() only merges vertices whose ENTIRE attribute set matches. A mesh built
triangle by triangle where every vertex carries its own colour therefore never merges its
corners, so generate_normals() averages inside each triangle only and every triangle keeps
its own normal - the surface renders as flat facets however smooth its shape is. Measured on
MountainTerrain: flat facets visible even with a flat grey albedo, which proved it was
shading and not texture. Fix: average normals by rounded world position after commit
(see _mountain_terrain, IBS_NOSMOOTHN=1 for the A/B). Any colour-carrying mesh in this
project will hit the same thing.

## "Cheez lagti hai" vs "cheez asar karti hai"

Do bilkul alag baatein hain, aur ek hi din me teen jagah ye bimari nikli:

1. Terrain vertex colour par hue desat step ke UPAR lag raha tha. Desat luminance-driven hai,
   isliye hue kabhi pahunchta hi nahi tha - aur frame dekh kar lagta tha "hue se kuch nahi hota".
   Hue desat ke NEECHE gaya, tab asar hua (sat 15.7 -> 20.6, L 107.8 -> 108.1).
2. Terrain displacement ka guard `y > 30` par tha. Ghat road 130 m par hai, isliye guard kabhi
   chala hi nahi - code chal raha tha, asar zero.
3. CI "fail" dikha rahi thi jabki kuch chala hi nahi tha.

Sabak: koi bhi change ke baad, ye sabit karo ki wo apne output tak pahunchta hai - ek naap jo
badalna chahiye tha, ya ek flat colour jo dikhna chahiye tha. Warna "lagta hai" ko "asar karta
hai" samajh liya jata hai.

## Jitne round, utni hi wo cheez matter nahi karti

Wall ke foot ka malba chaar round chala: pehle sadak par tha (galat), phir size
bada tha, phir flat plates the, phir pull-off chahiye tha - aur pull-off banane ke
liye accepted wall ko hilana padta. Aakhir me wo 151-652 px ke beech hi raha, yani
1x par dikhta hi nahi.

Niyam: do round tak kisi detail ko theek karna theek hai. Teesre round par ruk kar
poochho ki wo cheez frame me kitni badi hai. Agar uske liye koi accepted cheez
(wall, road, palette) badalni pade, to jawab "nahi" hai. Bike 40-60 km/h par
chalti hai aur aankh sadak par hoti hai: jo cheez screenshot me dekhne layak hai
par khelte waqt koi nahi dekhta, wo feature nahi hai.

Malba code git history me hai (commit 204bed01, f2e0b6e4) - wapas chahiye to
wahan se, par default me wall ke foot par kuch nahi.

## Barish poora nahi lagta jab tak sadak geeli na ho

Frame me barish ki streak aa gayi (R98: 400 particles, 1 draw call, 1199 px), par
asphalt waisa hi sookha hai - aur asli barish me sabse bada tell wahi hai: sadak
gehri aur chamakdar ho jati hai. Iske liye road material par wetness aur reflection
chahiye, jo step H (planar reflections) ka kaam hai. Jab H par kaam ho, ye line
yaad rakhni hai warna barish hamesha "streak gir rahi hain par zameen sookhi hai"
jaisi lagegi.

## Static triangles jhooth bolte hain - drawn naapo

Scene me maujood triangles ginnna (node walk) ek bekaar number hai jaise hi
culling kaam karti ho: wo kabhi nahi badalta chahe phone par 10 lakh tris draw hon
ya 2 lakh. Asli number renderer se lo, ek frame render hone ke baad:

    RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
    RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)

`scenes/drawaudit.tscn` (IBS_AUDIT_Q, IBS_CAM, IBS_HIDE=<keyword>) yahi karta hai,
aur ek-ek group chhupa kar batata hai ki kis category ka asli kharcha kitna hai.
29 Dec ka naap, LOW, sadak ka camera: prim 1,381,169, dc 469 - aur usme road 269k,
buildings 241k, trees 154k, rock 96k, wires 72k.

## Window trim par mehnat mat karo

Khidki ki trim (85,648 boxes, static 1.03M tris) static scene ka ek-tihai hai, par
drawn sirf ~26k - culling use pehle hi hata deti hai. 12 tris ko 6 karne se drawn
1.9% gira aur street frame me 9902 px badal gaye, kyunki quads ki winding ulti thi
(Godot me clockwise = front face) aur jamb ka side face gayab tha. Poora box hi
sahi shape hai; 12 -> 10 tris se sirf 17% bachta. Revert (commit 22f98723 me tool,
trim wapas jaisa tha).

## Street ke frames do baar same nahi aate - traffic chal raha hota hai

Ek hi build ke do abstill renders 821 px alag nikle (bbox x 255-358, y 159-195 -
wahi jagah jahan gaadiyan hain). Yani street camera se before/after diff lena
bekaar hai: 1000-1400 px ka farq traffic ka shor hai, change ka nahi.

A/B ke liye:
- ghat/road ke frames (shot_road.tscn) - wahan traffic nahi, 55 px ka farq asli
  change tha
- ya drawn primitives ka number (drawaudit) - wo deterministic hai
- ya IBS_EXTRAMAGENTA se magenta pixel count (geometry dikh rahi hai ya nahi)
- street frame sirf dekhne ke liye theek hai, naapne ke liye nahi

## Step B, 30 Dec: what actually moves the look, and what does not

Material knobs are a dead end on this project, measured three ways:
- bike paint roughness 0.20 -> 0.10 + specular 0.72 -> 1.00: 84 px >12 on the bike crop
  against a 46 px noise floor, and no visible difference at 3x. Shipped values stay.
- road mat_asphalt roughness 0.82 -> 0.15 -> 0.0: 0 px. The road is drawn with mat_asphalt_sh,
  not with mat_asphalt, so that material is never on screen.
- ghat mat_rock roughness/metallic/specular: 0-6 px. The cut face is drawn with mat_rock_sh
  (already a full PBR shader: masonry tile, height-field normal, AO, specular_schlick_ggx).
Conclusion: the flat look comes from geometry and surface detail, not from tuning knobs.

Deterministic A/B rig: IBS_NOTRAFFIC=1 spawns the traffic manager with zero vehicles and zero
pedestrians. Street camera and bikeshot then give the same frame twice from the same build
(street 0 px; bikeshot 46 px, the rider's idle sway). Every before/after measurement uses it,
and every report carries the noise floor next to the change.

Windows: sills, chhajja, jambs and lintel already existed (_win_trim, five boxes per window,
cullable) and the windows still read as stickers. Two reasons, both fixed by drawing rather
than cutting: the glass sits 7 cm PROUD of the wall (a real recess needs a hole in the kit mesh,
which is not allowed), and #b6ad9c trim vanished against the cream walls (#cfb98d / #ece7db).
IBS_REVEAL=1 adds a dark ring 5 mm behind the glass (+1.14% drawn at LOW q0), IBS_SILL=1 adds
the brighter ledge and its shadow line (+2.28% total).

## Gate: run it BEFORE the push, and let it see runtime errors

`--check-only --script FILE | grep "Parse Error"` passed a file that called Color.desaturated(),
which does not exist in Godot 4, and a broken commit was pushed. Two holes: the compiler printed
"Function not found" (a string the grep did not match) and per-file checks cannot resolve autoloads
at all (world.gd alone reports "Identifier not found: GameState", which is not a bug).
tools/parsegate.sh now loads the real project headless and fails on SCRIPT ERROR, Parse Error,
Invalid call, Invalid get index, null instance, out of bounds - while filtering the llvmpipe/ALSA
noise (index_array_len, iw is null, ERR_CANT_OPEN), which is the software renderer, not the game.
It caught a real one on its first run: the winding gate called surface_get_material(0) on the
shop-opening QuadMesh, which reaches the scene as a mesh with no surfaces - three engine errors per
node. Guarded with get_surface_count() == 0.

## Release build: strip the IBS_* debug switches

Every tuning switch in this project is an environment read (267 names across scripts/, scenes/
and tools/). `tools/release_strip.py` rewrites them to their constant defaults:

    OS.get_environment("IBS_...")  ->  ""
    OS.has_environment("IBS_...")  ->  false

so the debug branches collapse at parse time and the exported build carries no switch a player
could set. Run it on a COPY of the project, then export from that copy:

    python3 tools/release_strip.py --root /path/to/export-copy
    python3 tools/release_strip.py --root /path/to/export-copy --check   # must print OK

`--check` exits non-zero if any read survives: run it as the last step before an export. Do not
run the strip on the working tree, which keeps the switches for A/B work.

## Roofs stay white

The building shells carry their own white roof slab and the parapet rings it instead of covering
it, so from above a roof reads as a white tray. Accepted: from the street it is never visible and
darkening every roof would cost prims nobody sees. If an aerial or drone camera is ever added,
darken the roof surface then.

## Drawn numbers, not mesh totals

`scenes/drawaudit.tscn` with `IBS_AUDIT_Q=0` (LOW, the phone tier) or `2` (HIGH) prints the drawn
primitive count, draw calls and object count from `RenderingServer.get_rendering_info`. Static
scene counts are not evidence once culling is on: quote the drawn numbers from this audit.

## release_strip.py — tested end to end (R172)
`python3 tools/release_strip.py --root DIR` rewrites every `OS.get_environment("IBS_*")` /
`OS.has_environment(...)` read into a literal (346 reads in 22 files), keeping the expression valid
(`var _nt: = "" == "1"`). Then `--check` prints `RELEASE CHECK OK`.

Test on a copy (`/tmp/rel` = scripts + scenes + tools + project.godot, assets symlinked):
- `bash tools/parsegate.sh` in the stripped copy: **PARSE GATE OK**.
- drawaudit on the stripped copy, with the two stripped switches forced back on in a scratch copy
  (`_nt = true`, `q = 0`): **prim=941537 dc=477 objs=793** — identical to the real build at
  IBS_AUDIT_Q=0 IBS_NOTRAFFIC=1. The strip changes no geometry.

GOTCHA: a copy of the project without the `.godot` folder fails the gate with
`Identifier "BikeDB" not declared` — Godot has no global class cache yet, so `class_name` globals are
unknown. An unstripped copy fails the same way, so it is not the strip's doing. Run
`godot --headless --path DIR --import` once (or export normally, which imports) before gating a fresh
checkout.

## City asphalt wear: a separate late pass, own RNG (R181)

Adding draws to the road pass re-rolled the whole city (+33,532 prim, cap +14,405 over) because
`_road_patches` takes from the shared `rng`. So city wear is now its own pass, `_city_road_patches()`,
called at the very end of the city build (after `_build_hoardings()`), drawing only from
`RandomNumberGenerator` with `pr.seed = 20261230`. The shared stream gains and loses nothing.

Proof it moved nothing else: `IBS_NOPATCH=1` renders the pre-pass build. Diffed against the frame
from HEAD `3819729` at the street camera (`9.1,0.2,30,0,0.06,1,10`): **0 differing pixels**.

Measured at the standard street camera (LOW, `IBS_AUDIT_Q=0`, `IBS_NOTRAFFIC=1`):
prim 962,741 -> 970,947, dc 478 -> 479, objs 794 -> 795. Patches get their own mesh on the
existing `mat_drain` material (no new material), which is the +1 dc.

What is in the pass (`CITYPATCH 1696`):
- a repaired utility trench 0.44 m wide running with the road in one lane, broken into runs.
- a tar seam 0.34 m wide across the full road width every 35-45 m.

Blotches (1.6-4.2 m x 0.36-0.68 m) were removed on the parent's call: a 2 m blob 20 m away is two or
three pixels tall, so it read as dirt on the lens rather than wear, and it was most of the prim cost.
Strips are what read at eye level because they stay on screen across the road width.

Measured after the removal: **prim 966,133, dc 479, objs 795** at the street camera (HEAD `3819729`
was 962,741 / 478 / 794), so the pass costs +3,392 prim and +1 dc, and the removal saved 4,814.
Pixel diff against the NOPATCH frame: 18,849 pixels at the junction camera (1.7 m) and 12,773 at
1.2 m eye height, max channel delta 60 - stronger than the version that still had blobs.
`IBS_PATCHDBG=1` draws the pass white and unshaded, for checking placement.

First attempt was blotches only, one per ~15 m: it changed **310 of 921,600 pixels** at the street
camera, which is what sent the work to strips.

## Highway median: trees, not cones (R184)

The median hedge was one prism plus two cones per clump. From the saddle it read as pale paper
pyramids, for two reasons that had nothing to do with each other:

1. A cone has a clean pointed silhouette, and no tree has one.
2. The colours were sRGB values written straight into vertex colours. A vertex colour is linear, so
   linear 0.175 displays as sRGB 0.46 - the "dark olive" came out pale sage. Every colour in this
   pass now goes through `srgb_to_linear()`.

Now: bush clumps are two rounded blobs (24 + 10 tri), and every 14-22 m a tree - a six-sided prism
trunk (18 tri, #6b5a44, 0.22-0.30 m thick, 1.1-2.0 m) under a crown of three rounded lumps: the
main one 7 segments x 4 rings with an egg profile (widest at the middle, 0.55r at the top, 0.63r at
the bottom, radius jittered 8%, one colour per triangle) plus two smaller blobs at different
heights and sides. 80 triangles a tree.

Measured (LOW q0, IBS_NOTRAFFIC=1): highway camera `IBS_CAM="-3.92,1.32,636.6,0,0.9,650"`
322,835 -> 327,571 prim, dc 156 and objs 472 unchanged (+4,736 prim). Street camera unchanged at
966,133 / 479 / 795: the median is 400+ m away and culled from there.

Frames: `IBS_CAMAT="0,0.9,650,-0.28,0.03,-0.96,14"` and `IBS_CAMAT="0,1.2,660,-0.18,0.02,-0.98,26"`.

GOTCHA: `_blob()` was already taken by the ground-patch fan; the crown helper is `_crown_blob()`.

Follow-up (same day, parent's two notes): the crown now uses the bush clump's own palette - it sits
higher and catches more sun, so a brighter green read as a different plant standing in the hedge -
and the trunk starts 0.25 m under the soil, so a median that is not perfectly level never shows a
gap under a tree. Tri counts unchanged: 80 a tree, 34 a bush clump.

## Kerb nali, recessed at no cost (R186)

The nali was a flat strip 8 mm above the footpath: a dark stripe, not a channel. It is now sloped -
its kerb-side edge 5 cm below the footpath, its inner edge flush - so the channel is lowest at the
kerb, where a nali actually drains, and the 5 cm step reads as the channel's outer wall with the
kerb face behind it.

The first version added a second wall quad up the inner side: measured at **+10,476 prim** (966,133
-> 976,609, dc unchanged) for a face you cannot see from the road. Dropped. The sloped strip uses the
same two triangles as the flat one, so the recess is free: prim stays 966,133 / dc 479 / objs 795.

Honest note: at 10 m the change is 1-2 px. It reads as a groove line from close range and as nothing
from the saddle. Kept because it costs nothing.
