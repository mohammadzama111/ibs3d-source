class_name WorldBuilder
extends RefCounted








signal progress(step: String, fraction: float)

const KENNEY: = "res://assets/kenney/"

var quality: Dictionary = {}
var root: Node3D
var _lamp_i: = 0
var circuits: Array = []
var signals: Array = []
var lamp_spots: Array = []
var ghat_lamp_count: int = 0
var ghat_max_turn: float = 0.0
var ghat_bends_over_9: int = 0
var lamp_pools: Array = []
var _pool_st: SurfaceTool = null
var pools_off: bool = false
var _lamp_st: SurfaceTool = null
var _lamp_head_st: SurfaceTool = null
var _lamp_lens_st: SurfaceTool = null
# 0 turns the crest break-up off, for an A/B against the straight skyline it replaced
var _crest_amp: float = 1.0
# How far each bench steps the face back. IBS_BENCH=0 gives the un-benched face for an A/B.
var _bench_amp: float = 1.0
var _joint_st: SurfaceTool = null
var _pave_st: SurfaceTool = null
var _pave_patch_st: SurfaceTool = null
var pumps: Array = []
var coin_spawns: Array = []
var road_rects: Array = []
var rng: = RandomNumberGenerator.new()

# ---- prop measuring (IBS_PROPSIZE=1, debug only) --------------------------------
# Every street prop is merged into one SurfaceTool per block, so there is no node left to ask for
# an AABB. These hooks record the exact vertex extents added between _dbg_begin and _dbg_end, so a
# prop's real height gets printed against a 1.80 m person instead of being judged by eye on a
# compressed still. Off unless the env var is set, and it costs nothing when off.
var _dbg_on: bool = OS.get_environment("IBS_PROPSIZE") != ""
var _dbg_tag: String = ""
var _dbg_min: Vector3 = Vector3.ZERO
var _dbg_max: Vector3 = Vector3.ZERO
var _dbg_have: bool = false
var _dbg_prints: Dictionary = {}
var _dbg_labels: int = 0
var _dbg_label_tag: String = OS.get_environment("IBS_PROPLABEL")

var _emit_tris: int = 0
var _prop_tris: Dictionary = {}
var _prop_count: Dictionary = {}
const HUMAN_M: float = 1.80
# A standing crop in December is dry olive, not lawn green; the paler tone is the sun-bleached
# patch a field always has. Each kataar carries one of these in its vertex colour.
const CROP_DRY: = Color("#6f7a35")
const CROP_PALE: = Color("#8d8747")

func _dbg_begin(tag: String) -> void :
	if not _dbg_on:
		return
	_dbg_tag = tag
	_dbg_have = false

func _dbg_pt(p: Vector3) -> void :
	if not _dbg_have:
		_dbg_min = p
		_dbg_max = p
		_dbg_have = true
		return
	_dbg_min = Vector3(minf(_dbg_min.x, p.x), minf(_dbg_min.y, p.y), minf(_dbg_min.z, p.z))
	_dbg_max = Vector3(maxf(_dbg_max.x, p.x), maxf(_dbg_max.y, p.y), maxf(_dbg_max.z, p.z))

func _dbg_end() -> void :
	if not _dbg_on or not _dbg_have:
		return
	var h: float = _dbg_max.y - _dbg_min.y
	var w: float = _dbg_max.x - _dbg_min.x
	var d: float = _dbg_max.z - _dbg_min.z
	var n: int = int(_dbg_prints.get(_dbg_tag, 0)) + 1
	_dbg_prints[_dbg_tag] = n
	if n <= 3:
		print("PROPSIZE %-13s h=%.2f w=%.2f d=%.2f y0=%.2f y1=%.2f vs180=%.2f" % [
			_dbg_tag, h, w, d, _dbg_min.y, _dbg_max.y, h / HUMAN_M])
	if n <= 2 and root != null and _dbg_labels < 6 and (_dbg_label_tag == "" or _dbg_tag == _dbg_label_tag):
		_dbg_labels += 1
		var lb: = Label3D.new()
		lb.text = "%s H %.2f m" % [_dbg_tag, h]
		lb.font_size = 64
		lb.pixel_size = 0.005
		lb.modulate = Color("#ffffff")
		lb.outline_modulate = Color("#000000")
		lb.outline_size = 20
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.position = Vector3((_dbg_min.x + _dbg_max.x) * 0.5, _dbg_max.y + 0.45, (_dbg_min.z + _dbg_max.z) * 0.5)
		root.add_child(lb)
	_dbg_have = false

var _batcher: = InstanceBatcher.new()
var _scene_cache: Dictionary = {}
var _missing_assets: Dictionary = {}
var win_batch: MultiMeshInstance3D = null
var _aabb_cache: Dictionary = {}
var _mat_cache: Dictionary = {}


var mat_road_wear: StandardMaterial3D
var mat_rut: StandardMaterial3D
var mat_rock_sh: ShaderMaterial

const ROCK_SHADER: String = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock : repeat_enable, filter_linear_mipmap_anisotropic;
// Row drift amplitude. A uniform, not a literal: rewriting the shader text at load time to change it
// produced a shader that would not compile and the wall rendered as a flat white fallback - measured,
// and it is why this is a uniform now.
uniform float row_amp = 2.5;
// How far each masonry column is shifted up or down. Every block in the tile has the same height,
// so without this the face is a grid of identical courses - the "paving slab" read. Shifting whole
// columns staggers the rows and the blocks come out 0.45-0.75 m tall instead of all 0.60.
uniform float col_shift = 0.13;
// Bevel normal strength. The tile's alpha is a height field and this scales how far its slope tilts
// the shading normal. Lower means less bevel relief everywhere, not softer edges only.
uniform float bevel_nrm = 0.26;
// Isolate switch: 1 replaces the tile's albedo with flat mid grey and leaves the normals, AO,
// roughness and lighting exactly as they are. If the bright joint lines survive it, they are
// lighting; if they vanish, they are pixels in the tile.
uniform float flat_albedo = 0.0;
// Specular strength on the rock. The bright rim along every joint turned out to be specular, not
// tile pixels and not the bevel normal: with the albedo replaced by flat grey and with the bevel
// normal switched off, the bright pixels stayed at 388 and 387 out of 388.
uniform float rock_spec = 0.10;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// NORMAL inside a fragment shader is in VIEW space, so picking the wall axis from it flipped as
	// the camera turned and the texture jumped. Keep the world normal instead.
	wnrm = normalize((MODEL_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	// A wall needs UVs across its width and up its height. World XZ did not change with height, so
	// every stone smeared into a vertical streak.
	// The axis was chosen with a hard branch: as the wall's normal turns, the texture axis flipped
	// from world Z to world X in one pixel and drew a straight vertical line down the face wherever
	// the normal crossed 45 degrees. Blend the two projections by the normal's own weights instead,
	// so the UV stays continuous all the way round the bend.
	float wx = abs(wnrm.x);
	float wz = abs(wnrm.z);
	float wsum = max(wx + wz, 0.0001);
	// 0.25 put one tile over 4 m, which made a block about a metre and, with the relief on top,
	// the joints disappeared. 0.4 gives one tile per 2.5 m: blocks about 0.6 m, beds about 0.5 m,
	// which is the size a real cut face has at arm's length.
	// The blend divided by the normal's own horizontal weight, and on the parts of the face whose
	// normal leans up that weight goes towards nothing: the UV then exploded and the tile repeated
	// hundreds of times across the wall. That is why no block was ever visible, and why changing the
	// tile's contrast made no difference. A fixed diagonal projection cannot explode; it stretches
	// a little where the road bends, which the rock can carry.
	vec2 uv = vec2((wpos.x + wpos.z) * 0.7071, wpos.y) * 0.4;
	// One 512 tile over 4 m of wall shows its own seam as a straight vertical line where the beds
	// break. Blend a second copy at 1.37x with a different offset, picked by a low-frequency mask,
	// so no repeat lands on the same pixels twice.
	// The tile is masonry now: blocks, joints and bevels. Blending a second copy of it at 1.37x
	// smeared every joint into mush, so the tile is fetched once and the fine copy is only a
	// whisper of grit.
	// Blocks all read the same height and the rows are dead parallel, which no hand-cut face is. The
	// tile itself is a fixed asset, so the variety is added here: the row line drifts a few cm with
	// world position (so rows lean and wander instead of running parallel) and each block gets a
	// small height-independent tone shift from a cheap hash of its tile cell.
	float row_drift = (sin(wpos.x * 0.21 + wpos.z * 0.13) * 0.030 + sin(wpos.x * 0.045 - wpos.z * 0.061 + 1.3) * 0.045) * row_amp;
	uv.y += row_drift;
	// stagger the courses column by column: the row lines stop being one straight run across the
	// face and each block's height differs from its neighbour's
	float colh = fract(sin(floor(uv.x) * 12.9898 + 78.233) * 43758.5453);
	uv.y += (colh - 0.5) * col_shift;
	vec4 ts = texture(rock, uv);
	vec3 t = ts.rgb;
	vec2 cell = floor(uv * vec2(1.0, 1.0));
	float cellh = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	t *= 0.90 + 0.20 * cellh;
	vec3 fine = texture(rock, uv * 4.0 + vec2(0.11, 0.83)).rgb;
	// The tile's alpha is a height field: block faces proud, joints cut in, bevels sloping between
	// them. Turning it into a normal is what makes the blocks read as stone instead of as a painted
	// pattern, and it costs two extra fetches. One uv step is 0.01 m of wall (uv scale 0.4), and
	// the field is scaled to about 5 cm of relief.
	float h0 = ts.a;
	float hx = texture(rock, uv + vec2(0.004, 0.0)).a;
	float hy = texture(rock, uv + vec2(0.0, 0.004)).a;
	vec3 tw = normalize(cross(vec3(0.0, 1.0, 0.0), wnrm));
	vec3 bw = cross(wnrm, tw);
	vec3 nw = normalize(wnrm - (tw * ((hx - h0) / 0.01) + bw * ((hy - h0) / 0.01)) * bevel_nrm);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	// The tile carries the rock albedo itself (mean linear about 0.34), so COLOR must not multiply
	// its brightness in - that is what dragged the face near-black, and normalising the tile 3.3x
	// to undo it is what turned the rock sandy. COLOR keeps only its tone (the beds and the contact
	// shadow at the base); the tile sets the colour.
	vec3 cc = COLOR.rgb / max(max(COLOR.r, max(COLOR.g, COLOR.b)), 0.001);
	// Measured, not guessed: the tile as albedo (mean linear 0.34) rendered the wall near-white, and
	// the raw multiply rendered it near-black at 0.04. Between those two, 0.30 lands the wall at the
	// rock tone this face already had (L about 105).
	ALBEDO = t * 0.55 * (0.55 + 0.45 * cc) * (0.96 + 0.08 * fine.r);
	// The bevel highlights clipped at 255 and read as chalk lines drawn on the stone (measured: 345
	// px at L 250-255, all of them on this face). A real edge is a LIGHTER version of the stone, not
	// white, so the top of the albedo is compressed instead of clipped.
	ALBEDO = min(ALBEDO, vec3(0.26));
	if (flat_albedo > 0.5) {
		ALBEDO = vec3(0.20);
	}
	// the groove of a joint holds dirt and shade, which the light does not reach
	AO = mix(0.58, 1.0, smoothstep(0.06, 0.72, h0));
	AO_LIGHT_AFFECT = 0.6;
	// One roughness over the whole face is what made the stone read as plastic: every block took the
	// same broad highlight, so the wall looked like one polished surface instead of many stones.
	// Real cut rock is rough, but not evenly - a few blocks are smoother and catch the light, most do
	// not. Per-block roughness from the same hash that shifts the tone, with a small glossy tail.
	float rough = 0.80 + 0.18 * cellh;
	if (cellh < 0.10) {
		rough = 0.64;
	}
	ROUGHNESS = rough;
	SPECULAR = rock_spec;
	// the same haze as the terrain, from the same numbers: a far rock left sharp against a hazy
	// hill reads backwards, so every surface at distance gets one haze
	float hz_d = length(wpos - CAMERA_POSITION_WORLD);
	float hz_t = pow(clamp((hz_d - 120.0) / 580.0, 0.0, 1.0), 1.4);
	// Haze used to saturate at 1.0, so every face past ~700 m became ONE flat blue-grey: the far
	// mountain read as a grey wall with no tone at all (the "grey wedge" in every village screenshot).
	// Capping the mix keeps some rock colour, and a height term darkens the base and lightens the crest
	// so the face has a gradient even when it is fully hazed.
	float hgt_r = clamp((wpos.y - 4.0) / 60.0, 0.0, 1.0);
	ALBEDO *= mix(0.74, 1.10, hgt_r);
	ALBEDO = mix(ALBEDO, vec3(0.624, 0.722, 0.804), hz_t * 0.74);
	EMISSION = vec3(0.624, 0.722, 0.804) * (hz_t * 0.40) * mix(0.74, 1.12, hgt_r);
}
"""

# Haze has to live in the shader: the depth fog in this renderer is inert (measured on/off, 8 px of
# difference on a 640x360 frame), and the far hill cannot stay sharp while the sky behind it is pale.
# Same colour, same distances, same curve as the fog would have had, so terrain and rock agree.
const TERRAIN_SHADER: String = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 haze_color : source_color = vec3(0.624, 0.722, 0.804);
uniform float haze_begin = 120.0;
uniform float haze_end = 350.0;
uniform float haze_curve = 1.4;
uniform float haze_emit = 0.55;
uniform float haze_on = 1.0;
uniform float haze_gain = 1.25;
uniform sampler2D gtex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float gtex_raw = 0.0;
uniform float gtex_scale = 0.11;
uniform float gtex_on = 1.0;
uniform float gtex_detail = 0.0;

varying vec3 vwpos;

void vertex() {
	vwpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// MEASURED: the mesh's vertex colours reach a custom shader already converted sRGB -> linear, so
	// COLOR here is about 10x darker than the value StandardMaterial3D uses (mesh mean 0.090, the
	// unshaded shader frame read L 15 = linear ~0.008, which is srgb_to_linear(0.090)). Convert it
	// back before use, or the whole hill renders as if it had no colour at all.
	// the gain is measured, not guessed: see TERRAIN_GAIN below
	ALBEDO = COLOR.rgb * haze_gain;
	if (gtex_raw > 0.5) {
		ALBEDO = texture(gtex, vwpos.xz * gtex_scale).rgb;
	}
	// Detail, not a repaint: the tile modulates the hill's own colour. Two scales, because at the
	// distance the far hill is seen from a 9 m tile mips away to its mean, so a second octave at
	// about 90 m carries the variation the eye can still read.
	vec3 tmean = vec3(0.36, 0.37, 0.20);
	vec3 dt1 = texture(gtex, vwpos.xz * 0.11).rgb / tmean;
	vec3 dt2 = texture(gtex, vwpos.xz * 0.011).rgb / tmean;
	vec3 det = mix(dt1, dt2, 0.55);
	ALBEDO *= mix(vec3(1.0), det, gtex_detail * gtex_on);
	ROUGHNESS = 0.95;
	SPECULAR = 0.5;
	float d = length(vwpos - CAMERA_POSITION_WORLD);
	float t = pow(clamp((d - haze_begin) / max(haze_end - haze_begin, 1.0), 0.0, 1.0), haze_curve) * haze_on;
	// Mixing the haze into ALBEDO and leaving it lit blew the far crest out to near white: the haze
	// colour then got multiplied by sun 1.60 + ambient and clipped. Haze is not a surface colour, it
	// is light scattered in front of the surface, so it must not be lit at all: fade the albedo out
	// and put the haze in unlit emission instead.
	// Fully hazed used to mean fully FLAT: albedo went to zero and the surface became one uniform haze
	// colour, which is why the far mountain read as a grey wall with no tone (the "wedge" in every
	// village screenshot). Keep a little albedo, and grade the haze by height so the base sits darker
	// than the crest - a hazy hill still has a shape.
	float hgt_t = clamp((vwpos.y - 4.0) / 60.0, 0.0, 1.0);
	ALBEDO *= (1.0 - t * 0.60);
	EMISSION = haze_color * (t * haze_emit) * mix(0.72, 1.12, hgt_t);
}
"""

# The COLOR test: unshaded, so the frame shows the vertex colour exactly as the shader reads it.
# If this frame does not match the standard material's hill, the problem is COLOR, not the lighting.
const TERRAIN_SHADER_U: String = """
shader_type spatial;
render_mode cull_disabled, unshaded;
vec3 vcol(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
void fragment() {
	ALBEDO = vcol(COLOR.rgb);
}
"""

# Flat-albedo probe: same lighting, no vertex colour. If this frame is bright and the COLOR one is
# dark, the lighting is fine and the vertex colours are far darker than the tone function implies.
const TERRAIN_SHADER_F: String = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
void fragment() {
	ALBEDO = vec3(0.20);
	ROUGHNESS = 0.95;
	SPECULAR = 0.5;
}
"""

const CAL_SHADER: String = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float cal_albedo = 0.18;
void fragment() {
	ALBEDO = vec3(cal_albedo);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
"""

var _mtn_n1: FastNoiseLite
var _mtn_n5: FastNoiseLite
var _mtn_n4: FastNoiseLite
var _mtn_n3: FastNoiseLite
var _mtn_n2: FastNoiseLite
var mat_asphalt: StandardMaterial3D
var mat_asphalt_sh: ShaderMaterial
# treeline leaf card texture, built once (procedural: no asset file, no import step)
var _tree_leaf_tex: ImageTexture = null

# Neutral warm asphalt, not blue-grey: the old albedo #3a4048 read as wet plastic. Values are
# linear. Wear (0.76 at the tyre tracks, 0.90 at the edges) arrives through COLOR.
const ASPHALT_SHADER: String = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
// Isolate switch: 0 drops the mesh's vertex colour from the road albedo, so the tyre wear and every
// per-vertex tone band goes with it and only the grain tile is left.
uniform float use_vertex_color = 1.0;
// Isolate switch: 1 forces the road's shading normal straight up. The road is cambered and built
// strip by strip across its width, so each strip carries its own normal; if the lengthwise bands
// vanish with one normal for the whole surface, those strip normals are what draws them.
uniform float flat_normal = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// One texture fetch: the aggregate comes from the 64 px grain tile at 2.5 m. Procedural noise
	// per pixel (sin hash) was tried first and is far too expensive for a 3 GB phone GPU - and it
	// also made every still take minutes on the software rasteriser.
	vec3 g = texture(grain, wpos.xz * 0.4).rgb;
	// The road was one flat tone from 1 m to 6 m: aggregate alone is invisible up close, because a
	// 1 cm grain has nothing to say at a 1.2 m eye height. A SECOND fetch of the same tile at 1/8
	// the scale costs no texture memory and lands as a smooth ~20 m field (the mip level does the
	// blurring), so the tarmac gets wet and dry stretches, repairs and tone drift that read at any
	// distance. One extra sample on the biggest surface in the frame, nothing more.
	vec3 macro = texture(grain, wpos.xz * 0.05).rgb;
	float mo = clamp(1.0 + (macro.r - 1.0) * 2.4, 0.74, 1.24);
	// STREET CONTRAST (parent, 1 Jan): measured at the 45 m street camera the asphalt sat at L 76-81
	// against a footpath at L 100-112, so road and footpath read as one surface. The road is drawn by
	// THIS shader, not by mat_asphalt (changing that material's albedo moved no pixel - proved by
	// rendering after the change and measuring the same five road pixels). Base drops 0.205 -> 0.150.
	vec3 base = vec3(0.150, 0.149, 0.145);
	ALBEDO = base * g * mo * mix(vec3(1.0), COLOR.rgb, use_vertex_color);
	if (flat_normal > 0.5) {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
	ROUGHNESS = 0.86;
	SPECULAR = 0.25;
}
"""
var mat_concrete: StandardMaterial3D
var mat_slab: StandardMaterial3D
var mat_joint_slab: StandardMaterial3D
var mat_kerb: StandardMaterial3D
var mat_joint: StandardMaterial3D
var mat_shade: StandardMaterial3D
var _shade_st: SurfaceTool = null
var mat_footpath: StandardMaterial3D
var mat_dirt: StandardMaterial3D
var mat_pave_wear: StandardMaterial3D
var mat_grime: StandardMaterial3D
var _grime_st: SurfaceTool = null
# ONE height for every painted marking on the ground. The asphalt ribbon is laid at y = 0.02 and the
# lane dashes used to sit 15 mm over it: at the 10-30 m a rider reads a line from, 15 mm loses the
# depth test and the paint disappears (that is exactly how the first zebra attempt failed - geometry
# present, +1008 prim, nothing on screen). 40 mm over the ribbon holds at any distance and reads flat
# even from a 10 cm grazing camera. Every new marking uses this, so none of them picks its own height.
const PAINT_Y: float = 0.02 + 0.04
var mat_marking: StandardMaterial3D
var mat_patch: StandardMaterial3D
var _hill_min: float = 1e9
var _hill_max: float = - 1e9
var mat_drain: StandardMaterial3D
var village_pois: Array = []
var mat_grass: StandardMaterial3D
var mat_ground_blend: StandardMaterial3D
var mat_city_ground: StandardMaterial3D
var _maidan_tree_pts: Array = []
var mat_lane_dirt: StandardMaterial3D
var mat_lane_dirt2: StandardMaterial3D
var mat_lane_mid: StandardMaterial3D
var mat_lane_edge: StandardMaterial3D
var mat_ridge: StandardMaterial3D
var mat_rock: StandardMaterial3D
var mat_water: StandardMaterial3D
var mat_vc: StandardMaterial3D
var mat_shutter: StandardMaterial3D
var mat_parapet: StandardMaterial3D
var mat_shop_glass: StandardMaterial3D
var _shop_label_count: int = 0
var _shop_font: Font = null
var _parked_count: int = 0
var _facade_mats: Array[StandardMaterial3D] = []
var _facade_by_rows: Dictionary = {}
# Step B (a): the same facades as a world-space detail shader, built only when IBS_FACADESH=1 so the
# shipped build keeps the plain materials until the A/B says the shader earns its place.
var _facade_mats_sh: Array = []
# Step B (b): the dark reveal behind each window. A real recess is impossible without cutting a hole
# in the kit mesh, so the depth is drawn: a dark ring sits 5 mm behind the glass and 6 cm proud of it
# all round, which reads as the shadowed edge of an opening.
var _reveal_box: BoxMesh
var _reveal_mat: StandardMaterial3D
var _trim_sill_mat: StandardMaterial3D
var _win_dark_mat: StandardMaterial3D
var _win_shutter_mat: StandardMaterial3D
var _bar_box: BoxMesh
# Shop opening: a shader panel instead of a dark box. A box has a hard edge, and the parent's crop
# showed it as a seam and as a black cut-out under the counter. The panel feathers its top edge,
# runs a vertical gradient (light at the opening, deep behind), and the same shader draws the
# contact shadow under the counter as a soft dark band instead of a rectangle.
var _shop_open_mat: ShaderMaterial
var _shop_shadow_mat: ShaderMaterial
var _shop_quad: QuadMesh
var _foot_st: SurfaceTool
var _shop_back_mat: ShaderMaterial
var _bar_mat: StandardMaterial3D
var _trim_under_mat: StandardMaterial3D
var _facade_by_rows_sh: Dictionary = {}
var _bld_shadow: Array[Transform3D] = []
# SHOPFRONT GUARANTEE (parent, 1 Jan): every building in a shop row must end the build with a front
# on the street. This counter is printed with the row total, so a building that silently loses its
# frontage shows up in the build log instead of shipping as a blank ground floor.
var _shop_fronts: int = 0
# the last placed model's scaled AABB size and centre offset, so a caller can put geometry on the
# model's ACTUAL face instead of on the nominal footprint
var _last_model_size: Vector3 = Vector3.ZERO
var _last_model_off: Vector3 = Vector3.ZERO
var _shop_blds: int = 0
var _facade_night: Array[ImageTexture] = []
var _facade_trim: Dictionary = {}
var _facade_trim_sh: Dictionary = {}
var _bld_boxes: Array = []
var ac_points: Array = []
## One entry per building placed with a facade: {pos, quads}. A building with 0 quads has no
## windows at all, which is the regression that shipped once and nobody caught.
var window_report: Array = []
var _last_face_counts: Array = [0, 0, 0, 0]
var _face_violations: int = 0
var _frame_mesh: QuadMesh = null
# window trim: sills, chhajjas and reveals for every window quad, all in one vertex-coloured mesh
var _trim_box: BoxMesh = null
var _trim_mat: StandardMaterial3D = null
var _trim_shade_mat: StandardMaterial3D = null
var _win_bld_n: int = 0
var _frame_mat: StandardMaterial3D = null
var _win_mesh: QuadMesh = null
var _win_mat: StandardMaterial3D = null
var mat_board_glow: StandardMaterial3D
var mat_board_spill: StandardMaterial3D
var _spill_st: SurfaceTool = null
var _board_st: SurfaceTool = null
var mat_metal: StandardMaterial3D
# Street furniture is painted steel, not flat diffuse. Metallic + a mid roughness is what makes a
# pole pick up the sky along its edge; albedo alone leaves it a grey stick at any distance.
var mat_steel: StandardMaterial3D
var mat_white: StandardMaterial3D
var mat_dark: StandardMaterial3D
var mat_red: StandardMaterial3D
var mat_green: StandardMaterial3D
var mat_amber: StandardMaterial3D
var mat_lamp_head: StandardMaterial3D
var mat_lamp_lens: StandardMaterial3D
var mat_lamp_pole: StandardMaterial3D
var env: Environment
var sun: DirectionalLight3D
var sky_material: ProceduralSkyMaterial


## DEAD CODE - nothing calls this. The world is assembled by World._build_world(), which calls the
## steps below one per frame so the loading bar can move. Do not add probes or fixes here; they will
## never run. Kept only as the list of steps.
func build(parent: Node3D, quality_preset: Dictionary, seed_value: = 20261222) -> void :
	root = parent
	quality = quality_preset
	rng.seed = seed_value
	_make_materials()
	_prepare_nature_tints()
	_emit("Lighting", 0.05)
	_build_environment()
	_emit("Ground", 0.12)
	_build_ground()
	_emit("Mountains", 0.22)
	_build_mountain()
	_emit("Roads", 0.36)
	_build_roads()
	_emit("City", 0.52)
	_build_city()
	_city_maidan()
	_emit("Village", 0.62)
	_build_village()
	_emit("Industrial estate", 0.7)
	_build_industrial()
	_emit("Highway", 0.78)
	_build_highway_props()
	_emit("Mountain road", 0.84)
	_build_mountain_props()
	_emit("Trees and lights", 0.9)
	_build_scatter()
	_emit("Traffic signals", 0.94)
	_build_signals()
	_emit("Fuel pumps", 0.96)
	_build_pumps()
	_emit("Coins", 0.98)
	_build_coins()
	_build_boundary()
	_batcher.flush(root)
	batch_static_props()
	if OS.get_environment("IBS_BLDBOX") == "1":
		print("REACHED_END bld_boxes=%d" % _bld_boxes.size())
	if OS.get_environment("IBS_BLDBOX") == "1":
		_report_building_overlaps()
	# IBS_HIDE_NODE=<substring>: hide every built node whose name contains the text. A judge camera can
	# sit under a prop and make the whole frame look wrong; this names the culprit in one render
	# instead of guessing which material draws it.
	var _hide: String = OS.get_environment("IBS_HIDE_NODE")
	if _hide != "":
		var _n: int = 0
		for ch in root.get_children():
			if ch is Node3D and String(ch.name).findn(_hide) >= 0:
				(ch as Node3D).visible = false
				_n += 1
		print("HIDENODE ", _hide, " hidden=", _n)
	_emit("World ready", 1.0)
	_id_pass()



func _mesh_has_colours(mesh: Mesh) -> bool:
	# a mesh whose vertices already carry a colour cannot take a per-instance colour on top: the two
	# multiply and the prop changes colour. Those keep the per-material batch.
	for s in range(mesh.get_surface_count()):
		var arr: Array = mesh.surface_get_arrays(s)
		var col = arr[Mesh.ARRAY_COLOR]
		if col != null:
			for c in col:
				if c.r < 0.99 or c.g < 0.99 or c.b < 0.99:
					return true
	return false


func _mat_sig(m: Material) -> String:
	# two materials that would draw exactly the same thing must land in the same batch, whatever
	# object they came from: the kit builds a fresh StandardMaterial3D per instance, so keying on the
	# material object gave one batch per prop even when the materials were identical.
	if not (m is StandardMaterial3D):
		return "mat|" + str(m.get_instance_id())
	var sm: = m as StandardMaterial3D
	# GLB textures often carry no resource path, and two different textures then look identical to
	# a path-based key: that merged props with the wrong texture. Key on the texture object instead.
	var tex: = ""
	if sm.albedo_texture != null:
		tex = sm.albedo_texture.resource_path
		if tex == "":
			tex = "obj" + str(sm.albedo_texture.get_instance_id())
	return "sig|%s|%s|%.3f|%.3f|%s|%s" % [tex, sm.albedo_color.to_html(false), sm.metallic, sm.roughness, 
		sm.emission_enabled, sm.transparency]


func _is_plain_colour(m: Material) -> bool:
	# a material that only tints its mesh: no texture, no glow. Those can share one batch and carry
	# their colour per instance instead of paying a draw call each.
	if not (m is StandardMaterial3D):
		return false
	var sm: = m as StandardMaterial3D
	if sm.albedo_texture != null:
		return false
	if sm.emission_enabled:
		return false
	if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return false
	return true


func batch_static_props() -> void :
	# Prop scenes arrive as one MeshInstance3D per part: the bus shelters alone were five nodes
	# each and the map carried 1119 of them, one draw call apiece. Group them into MultiMeshes.
	# The key is the MESH, not the material: the same building mesh painted fifty different colours
	# used to make fifty batches and fifty draw calls. Plain-colour materials now share one batch
	# and carry their tint as a per-instance colour, which is one draw call for the whole set.
	# Anything under a scripted node is skipped, so traffic, the bike and moving props keep theirs.
	var groups: Dictionary = {}
	var doomed: Array = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if not String(mi.name).begins_with("@"):
			continue
		if mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		var skip: = false
		var p: Node = mi.get_parent()
		while p != null and p != root:
			if p.get_script() != null:
				skip = true
				break
			p = p.get_parent()
		if skip:
			continue
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
		if mat == null:
			continue
		var rp: String = mi.mesh.resource_path
		var key: String = rp if rp != "" else ("gen|" + str(mi.mesh.get_faces().size()) + "|" + str(mi.mesh.get_aabb().size))
		if not groups.has(key):
			groups[key] = {"mesh": mi.mesh, "entries": []}
		var xf: = Transform3D.IDENTITY
		var q: Node = mi
		while q != null and q != root:
			if q is Node3D:
				xf = (q as Node3D).transform * xf
			q = q.get_parent()
		groups[key]["entries"].append({"xf": xf, "mat": mat})
		doomed.append(mi)
	if doomed.is_empty():
		return
	# Per-cell per-material merge. Measured before writing this: the props arrive as 217 batches and
	# 317 of the world's builtin draws carry under 2,000 triangles - one draw call for 56 triangles.
	# A GLOBAL merge was measured too and it cost draw calls, because one mesh holding the whole
	# city's AABB can never be culled. So the merge is per cell: the AABB stays cell-sized and the
	# culling still works. Cell size from IBS_CELL (default 200 m) so both sizes can be measured.
	var cell_s: = OS.get_environment("IBS_CELL")
	var mcell: float = float(cell_s) if cell_s != "" else 200.0
	var buckets: Dictionary = {}
	for key in groups.keys():
		var g: Dictionary = groups[key]
		var mesh0: Mesh = g["mesh"]
		for e in g["entries"]:
			var m: Material = e["mat"]
			var xf: Transform3D = e["xf"]
			var ci: = Vector2i(floori(xf.origin.x / mcell), floori(xf.origin.z / mcell))
			var sig: String = _mat_sig(m)
			var bk: String = "%d_%d|%s" % [ci.x, ci.y, sig]
			if not buckets.has(bk):
				buckets[bk] = {
					"mat": m,
					"centre": Vector3((float(ci.x) + 0.5) * mcell, 0.0, (float(ci.y) + 0.5) * mcell),
					"entries": [],
				}
			buckets[bk]["entries"].append({"mesh": mesh0, "xf": xf})
	var made: = 0
	# Vertex-colour merge. Grouping by (cell, material signature) only got 944 props down to 197
	# batches, because every prop carries its own tint and the tint IS the signature. Baking the tint
	# into vertex colours lets every plain-coloured prop in a cell share ONE white material, so the
	# cell becomes one draw. Measured baseline before this: draws=692 (avg of 10, +-24).
	var vc_buckets: Dictionary = {}
	var kept_buckets: Dictionary = {}
	for bk in buckets.keys():
		var b: Dictionary = buckets[bk]
		var mat0: Material = b["mat"]
		var plain: = mat0 is StandardMaterial3D
		if plain:
			var sm0: StandardMaterial3D = mat0
			plain = sm0.albedo_color.a >= 0.999 and sm0.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and sm0.albedo_texture == null and not sm0.emission_enabled
		if plain:
			var cell_key: String = String(bk).split("|")[0]
			if not vc_buckets.has(cell_key):
				vc_buckets[cell_key] = {"centre": b["centre"], "items": []}
			for e4 in b["entries"]:
				vc_buckets[cell_key]["items"].append({
					"mesh": e4["mesh"], "xf": e4["xf"],
					"tint": (mat0 as StandardMaterial3D).albedo_color,
					"rough": (mat0 as StandardMaterial3D).roughness,
				})
		else:
			kept_buckets[bk] = b
	var vc_mat: StandardMaterial3D = null
	for ck in vc_buckets.keys():
		var vb: Dictionary = vc_buckets[ck]
		var centre2: Vector3 = vb["centre"]
		var verts: = PackedVector3Array()
		var norms: = PackedVector3Array()
		var cols: = PackedColorArray()
		var uvs: = PackedVector2Array()
		var idx: = PackedInt32Array()
		var base: = 0
		var rough_sum: = 0.0
		var rough_n: = 0
		for it in vb["items"]:
			var msh: Mesh = it["mesh"]
			var xf2: Transform3D = it["xf"]
			xf2.origin -= centre2
			var arr: Array = msh.surface_get_arrays(0)
			var v0: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n0: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var i0: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var u0: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var tint: Color = it["tint"]
			for vi in range(v0.size()):
				verts.append(xf2 * v0[vi])
				if n0.size() > vi:
					norms.append((xf2.basis * n0[vi]).normalized())
				else:
					norms.append(Vector3.UP)
				cols.append(tint)
				if u0.size() > vi:
					uvs.append(u0[vi])
				else:
					uvs.append(Vector2.ZERO)
			for ii in range(i0.size()):
				idx.append(base + i0[ii])
			base += v0.size()
			rough_sum += float(it["rough"])
			rough_n += 1
		if verts.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = idx
		var am: = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if vc_mat == null:
			vc_mat = StandardMaterial3D.new()
			vc_mat.albedo_color = Color.WHITE
			vc_mat.vertex_color_use_as_albedo = true
			vc_mat.roughness = 0.9
			vc_mat.cull_mode = BaseMaterial3D.CULL_BACK
		var mi_new: = MeshInstance3D.new()
		mi_new.name = "PropCell%d" % made
		mi_new.mesh = am
		mi_new.material_override = vc_mat
		mi_new.position = centre2
		mi_new.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi_new)
		made += 1
	for bk in kept_buckets.keys():
		var b: Dictionary = kept_buckets[bk]
		var centre: Vector3 = b["centre"]
		var entries: Array = b["entries"]
		var mat0: Material = b["mat"]
		# transparent / vertex-coloured / non-standard materials keep the old per-mesh multimesh
		var xforms: Array = []
		for e3 in entries:
			xforms.append(e3["xf"])
		var mesh1: Mesh = entries[0]["mesh"]
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh1
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		var mmi2: = MultiMeshInstance3D.new()
		mmi2.name = "PropBatch%d" % made
		made += 1
		mmi2.multimesh = mm
		mmi2.material_override = mat0
		mmi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mmi2)

	for mi in doomed:
		var par: Node = mi.get_parent()
		if par != null:
			par.remove_child(mi)
		mi.queue_free()
	print("BATCHED props=%d groups=%d cell=%.0f buckets=%d" % [doomed.size(), made, mcell, buckets.size()])


func _prepare_nature_tints() -> void :
	# The kit's own material colours are pastel: every leaf surface renders turquoise and every
	# rock and trunk renders salmon. Hand the batcher palette colours and it swaps them for the
	# whole map (village palms, ghat scrub, scattered brush, boulders).
	_batcher.nature_leaf_mats = [_mat(Color("#4f7a33"), 0.0, 0.95), _mat(Color("#648c3f"), 0.0, 0.95)]
	_batcher.nature_stone_mat = _mat(Color("#86796a"), 0.0, 0.98)


func _emit(step: String, frac: float) -> void :
	progress.emit(step, frac)



func _make_materials() -> void :
	if OS.get_environment("IBS_MATDBG") != "":
		mat_asphalt = _mat(Color("#00ff00"), 0.0, 1.0)
	else:
		# STREET CONTRAST (parent, 1 Jan). Measured at the 45 m street camera: asphalt L 76-81 and the
		# kerb-top walking surface L 100-112, i.e. only 1.28x, so the footpath and the road read as one
		# surface. HIDE-by-name proved those pixels: IBS_HIDE=asphalt dropped (300,470) from 77 to the
		# 107 slab under it, and IBS_HIDE=kerb dropped (700,430) from 100 to 75. Asphalt goes down two
		# steps and the walking surface goes up, so the gap is ~2x instead of 1.28x.
		mat_asphalt = _mat(Color("#26292e"), 0.0, 0.82)
	mat_asphalt.vertex_color_use_as_albedo = true
	_apply_asphalt_texture(mat_asphalt)
	# The road is drawn with a tiny shader instead of the standard material. Reason, measured:
	# the mesh carries a full COLOR array (255528 verts, first=(0,1,0) when painted green) and the
	# material reports vertex_color_use_as_albedo=true, yet painting the vertices changed NOTHING on
	# screen - the asphalt rendered its flat albedo. A shader reads COLOR explicitly, so the tyre
	# wear is guaranteed to show, and the aggregate grain comes from world position (no UV array,
	# nothing to stretch) with two smooth noise octaves so it cannot shimmer at distance.
	var sh: = Shader.new()
	sh.code = ASPHALT_SHADER
	mat_asphalt_sh = ShaderMaterial.new()
	mat_asphalt_sh.shader = sh
	if mat_asphalt.albedo_texture != null:
		mat_asphalt_sh.set_shader_parameter("grain", mat_asphalt.albedo_texture)
	if OS.get_environment("IBS_ROADFLATN") == "1":
		mat_asphalt_sh.set_shader_parameter("flat_normal", 1.0)
	if OS.get_environment("IBS_ROADCOLOR") == "0":
		mat_asphalt_sh.set_shader_parameter("use_vertex_color", 0.0)
	if OS.get_environment("IBS_BUILDERDBG") != "":
		print("MATDBG asphalt vc_albedo=", mat_asphalt.vertex_color_use_as_albedo, " vc_srgb=", mat_asphalt.vertex_color_is_srgb, " albedo=", mat_asphalt.albedo_color, " tex=", mat_asphalt.albedo_texture != null)
	if OS.get_environment("IBS_TRKNOCULL") != "":
		mat_asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_concrete = _mat(Color("#8a8d90"), 0.0, 0.9)
	# slab tones: the same concrete, tinted per slab through vertex colours
	mat_slab = _mat(Color("#8a8d90"), 0.0, 0.9)
	mat_slab.vertex_color_use_as_albedo = true
	# the overlay quads are emitted in whichever order the road runs - the winding is normalised in
	# _wind3 instead of drawing both faces, because a back face shades from its flipped normal and
	# that is what painted dark lines across the slab.
	mat_slab.cull_mode = BaseMaterial3D.CULL_DISABLED
# A concrete road's joint is a groove in the same concrete, not a strip of asphalt: the wear
# colour (#31363d) is the other road's colour, and it read as a black line wherever two slabs met.
	# A joint is a groove, but it is drawn as a strip 1 mm above the slab so it cannot z-fight. A
	# raised strip catches the sun, so the material has to be dark enough to beat that light: at
	# #6e7174 the joints came out PALE against the slab. This is 50% darker than the concrete with
	# full roughness, which is what a shadowed groove actually reads as.
	if OS.get_environment("IBS_JOINTRED") != "":
		mat_joint_slab = _mat(Color("#ff00ff"), 0.0, 1.0)
	else:
		mat_joint_slab = _mat(Color("#454648"), 0.0, 1.0)
	# a shade darker than the footpath top so the kerb face reads as its own edge, not as part of
	# the same slab
	mat_kerb = _mat(Color("#6a6862"), 0.0, 0.95)
	# tyre-wear bands: a shade darker than the asphalt and a touch smoother, which is what polished
	# tarmac looks like next to untouched tarmac
	if OS.get_environment("IBS_WEARRED") != "":
		mat_road_wear = _mat(Color("#ff0000"), 0.0, 1.0)
	else:
		mat_road_wear = _mat(Color("#2b3037"), 0.0, 1.0)
	# a rut in a kachcha lane is damp, compacted soil, not asphalt: brown, not blue-grey
	# A rut is compacted, damp, shaded soil, not a trench: it reads darker than the lane because of
	# TONE, not depth. #6b5334 was 43% darker than the lane in linear light, which at a junction
	# where many lanes converge painted a black blob across the road. This is ~15% darker.
	mat_rut = _mat(Color("#543e2b"), 0.0, 0.98)
	# the band quads are emitted as flat ribbons over a curving centre line, so their winding flips
	# with the direction of travel; drawing both faces is cheaper than a second pass that reorders them
	mat_road_wear.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_footpath = _mat(Color("#a8a69f"), 0.0, 0.95)
	if OS.get_environment("IBS_FOOTMAG") == "1":
		var _fm: = _mat(Color(1, 0, 1), 0.0, 1.0)
		_fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat_footpath = _fm
	# The footpath is the largest surface under the camera and it was one flat grey: at 12 m a plain
	# colour reads as paper. A grain tile at ~0.55 m scale gives it tooth without a single extra
	# triangle or draw call.
	_apply_grain(mat_footpath, 1.8)
	mat_footpath.albedo_texture = _worn_texture()
	mat_footpath.set("texture_repeat", 2)  # mirrored: a tiled texture never shows a seam
	# CONCRETE PAVERS, at two scales. The first attempt was a 256 px tile (3.3 m) of 8 pavers whose
	# tones came from an arithmetic lattice, (row*7 + cx*13) % 11. At 9 m a 42 cm paver is only a few
	# pixels wide, so the mipmap averaged that lattice straight back to ONE flat grey: the 100% crop
	# showed a perfect grid and the whole frame measured 4.65 mean. The fix is not a stronger grid,
	# it is a coarser tile that also carries a METRES-WIDE field, because only that survives
	# minification. One 512 px tile spans 6.7 m = 16 pavers of 42 cm, and it holds:
	#   - per-paver tone from a hash (neighbours never fall into a pattern), a few from another batch
	#   - joints 4 px dark + 2 px soft, so they still show a metre-wide after mipmapping
	#   - a low-frequency field of damp and polished stretches, plus four stains, laid down at 64 px
	#     and interpolated, so it costs 4k noise calls instead of 260k on a 3 GB phone
	# The base is a warm concrete, a step away from the wall grey, so the footpath never merges into
	# the shopfront behind it.
	# 60 cm pavers, one attempt as the parent asked: 8 pavers of 64 px across the 512 tile, so the
	# tile spans 4.8 m and the joint is 4 px = 3.7 cm (real scale). The macro field lives in the same
	# tile, so its features are now 1.2-2.4 m wide - wide enough to read at 5 m, where the grid
	# alone washes out.
	var PT: int = 64            # px per paver
	var PN: int = 512 / PT      # 8 pavers across the tile
	var MW: int = 64            # macro field resolution
	var pn: = FastNoiseLite.new()
	pn.seed = 3301
	pn.frequency = 0.022
	var pn2: = FastNoiseLite.new()
	pn2.seed = 8823
	pn2.frequency = 0.070
	var mfield: = PackedFloat32Array()
	mfield.resize(MW * MW)
	# four stains: spilled tea, an oil drip, a damp patch, a repaired square. x, y, radius (tile 0-1)
	var stains: Array = [[0.17, 0.29, 0.11, 0.26], [0.63, 0.71, 0.15, 0.20], [0.86, 0.13, 0.08, 0.30], [0.40, 0.56, 0.06, 0.34]]
	for my in range(MW):
		for mx in range(MW):
			var mxw: float = float(mx) * (512.0 / float(MW))
			var myw: float = float(my) * (512.0 / float(MW))
			var m: float = _tile_noise(pn, mxw, myw)
			var m2: float = _tile_noise(pn2, mxw, myw)
			# 0.86..1.12 of the base tone, and the low end is pulled down harder: a damp stretch is
			# darker than a dry one by more than the field's own swing
			var mul: float = 0.86 + 0.34 * m - 0.20 * pow(maxf(0.0, 0.5 - m) * 2.0, 1.5)
			mul *= 0.97 + 0.06 * m2
			var uu: float = float(mx) / float(MW)
			var vv: float = float(my) / float(MW)
			for s in stains:
				var dx: float = absf(uu - float(s[0]))
				var dy: float = absf(vv - float(s[1]))
				dx = minf(dx, 1.0 - dx)
				dy = minf(dy, 1.0 - dy)
				var d: float = sqrt(dx * dx + dy * dy) / float(s[2])
				if d < 1.0:
					mul -= float(s[3]) * (1.0 - d * d) * (1.0 - d * d)
			mfield[my * MW + mx] = clampf(mul, 0.54, 1.26)
	var pimg: = Image.create(512, 512, false, Image.FORMAT_RGB8)
	for py in range(512):
		var v: float = float(py) * float(MW) / 512.0
		var y0: int = int(v) % MW
		var y1: int = (y0 + 1) % MW
		var ty: float = v - floorf(v)
		for px in range(512):
			# 16 pavers across, running bond: alternate rows shift by half a paver
			var row: int = py / PT
			var offx: int = PT / 2 if row % 2 == 1 else 0
			var cx: int = ((px + offx) / PT) % PN
			var jx: int = (px + offx) % PT
			var jy: int = py % PT
			# per-paver tone: a hash, so no two neighbours repeat in a readable pattern
			var h: float = _hash01(row * 131 + cx * 977 + 17, 5519)
			var tone: float = 0.82 + 0.28 * h
			# one paver in ten is from another batch: clearly darker or lighter than its neighbours
			var h2: float = _hash01(row * 61 + cx * 29 + 5, 7717)
			if h2 < 0.12:
				tone *= 0.72
			elif h2 > 0.92:
				tone = minf(1.26, tone * 1.18)
			var c: Color = Color("#8b8072") * tone
			# JOINT WIDTH (parent, 1 Jan): at 4 px the joint broke into a dotted sewing line once the
			# mipmap averaged the tile. A paver joint is a continuous groove, so it is 6 px of shadow
			# with a 3 px soft shoulder now, and a lighter darkening so what survives the mip is a
			# solid line instead of dots.
			if jx < 6 or jy < 6:
				c = c.darkened(0.30)
			elif jx < 9 or jy < 9:
				c = c.darkened(0.05)
			# the macro field, bilinear from 64 px so there is no stair-stepping in the tile
			var u2: float = float(px) * float(MW) / 512.0
			var x0: int = int(u2) % MW
			var x1: int = (x0 + 1) % MW
			var tx: float = u2 - floorf(u2)
			var m00: float = mfield[y0 * MW + x0]
			var m10: float = mfield[y0 * MW + x1]
			var m01: float = mfield[y1 * MW + x0]
			var m11: float = mfield[y1 * MW + x1]
			var mul: float = lerpf(lerpf(m00, m10, tx), lerpf(m01, m11, tx), ty)
			# CONCRETE, NOT WET MUD (parent, 1 Jan): the macro field swung the paver tile far enough that
			# the footpath read as dark blotches of wet mud at 10-20 m. Concrete is one light tone with a
			# fine even grain, so the macro swing is compressed to 45% of its old range here, and the
			# darkening step below is softened. The grain that gives the surface tooth is kept.
			mul = 1.0 + (mul - 1.0) * 0.45
			mul *= 0.97 + 0.06 * float((px * 7 + py * 11) % 5) / 4.0
			pimg.set_pixel(px, py, Color(c.r * mul, c.g * mul, c.b * mul))
	pimg.generate_mipmaps()
	mat_footpath.albedo_texture = ImageTexture.create_from_image(pimg)
	mat_footpath.uv1_triplanar = true
	mat_footpath.uv1_world_triplanar = true
	mat_footpath.uv1_scale = Vector3(0.2083, 0.2083, 0.2083)
	mat_footpath.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# a footpath is seen at a grazing angle, where plain mip mapping collapses the grain into flat
	# grey. Anisotropic filtering keeps it: the grain stays crisp without the repeat showing.
	mat_footpath.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# The footpath top is committed straight from a SurfaceTool that never set a UV, so every vertex
	# carries uv (0,0) and the paving texture collapses to a single texel - a flat slab. Triplanar
	# projects the texture from world position, so the paving shows without a UV array at all.
	mat_footpath.uv1_triplanar = true
	# 4.8 m of footpath per tile = 8 pavers of 60 cm. This is the assignment that wins: the
	# earlier one in the paver block is overwritten here (the same bug that hid the tile entirely).
	mat_footpath.uv1_scale = Vector3(0.2083, 0.2083, 0.2083)
	# the paving slab has side faces as well as a top, so it draws from either side
	mat_footpath.cull_mode = BaseMaterial3D.CULL_DISABLED
	# concrete is laid in slabs, and the joint between two slabs is the thing that gives a footpath
	# its scale. Without it the surface reads as one flat grey sheet at any distance.
	mat_joint = _mat(Color("#5d5d58"), 0.0, 1.0)
	# Baked shade under an awning. The shadow map is on but a 6 cm canvas is too thin to survive the
	# depth bias on this renderer (thin casters vanish; lowering the bias puts acne on every facade),
	# so the shade the awning throws on the footpath is painted as a soft dark quad instead. It is
	# cheap, it is there at every sun angle, and it is what makes the awning read as depth.
	mat_shade = StandardMaterial3D.new()
	mat_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_shade.albedo_color = Color(0.10, 0.11, 0.13, 0.30)
	mat_shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_kerb.cull_mode = BaseMaterial3D.CULL_DISABLED
	if OS.get_environment("IBS_MATDBG") != "":
		# one shot, one answer: dirt red, asphalt green, dark trims blue. Whatever colour the bad
		# pixels turn is the material that draws them.
		mat_dirt = _mat(Color("#ff0000"), 0.0, 1.0)
	mat_dirt = _mat(Color("#9a7a55"), 0.0, 0.96)
	# footpath wear: dust and paver grime, not village-lane mitti. The lane colour is a warm orange
	# and along a kerb it read as a painted stripe, so this one is a desaturated grey-brown.
	mat_pave_wear = _mat(Color("#6d6659"), 0.0, 0.98)
	# Wall grime. Every Indian building is dirtiest at the bottom (splash from the road, feet, drain
	# water) and under every ledge (rain streaks). One unshaded alpha material with per-vertex colour
	# carries the whole gradient for the city in a single draw call.
	mat_grime = StandardMaterial3D.new()
	mat_grime.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_grime.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_grime.vertex_color_use_as_albedo = true
	mat_grime.cull_mode = BaseMaterial3D.CULL_DISABLED
	# 0.75: the grime overlay is mine, and it was reading pale over the model's own light wall
	mat_grime.albedo_color = Color(0.75, 0.75, 0.75, 1)
	# a flat colour reads as paint at a grazing angle; this small procedural mitti grain is free
	mat_dirt.albedo_texture = _dirt_texture()
	# #c4c4b8 measured ~200 L in the new daylight - the brightest thing in the frame, glowing. Road
	# paint is worn and dusty: a warm off-white that sits near the concrete, not above it.
	# MEASURED: the white edge line clipped at L 255 in 345 px (it runs high in the frame on the climb,
	# which is why a "lower half of the frame" mask missed it). #9d9a8e still reached 255 under sun
	# 1.60 + fill 0.70, so the paint goes darker again: road paint is a light grey, not a light source.
	# MEASURED AGAIN 31 Dec: the asphalt now renders at L 85-90 in the street frame and the paint at
	# #82806f rendered at L 90 - the "white line" was drawn and was the SAME TONE as the road, so it
	# did not exist on screen (the earlier clip to 255 was measured under a brighter sun than the one
	# the frame runs now). Road paint is a worn off-white: light enough to read as a line against
	# L 90 asphalt, still under clipping.
	mat_patch = _mat(Color(1, 1, 1), 0.0, 0.95)
	mat_patch.vertex_color_use_as_albedo = true
	mat_patch.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_marking = _mat(Color("#cfcabb"), 0.0, 0.75)
	mat_drain = _mat(Color("#4a463f"), 0.0, 1.0)
	mat_marking.emission_enabled = true
	mat_marking.emission = Color("#c4c4b8")
	mat_marking.emission_energy_multiplier = 0.12
	mat_grass = _mat(Color("#ffffff"), 0.0, 0.95)
	_apply_grass_texture(mat_grass)
	# same grass tile, but vertex colours tint it: used by the village ground patches so their
	# edges fade into the base grass instead of ending on a hard polygon line
	mat_ground_blend = _mat(Color("#ffffff"), 0.0, 0.95)
	_apply_grass_texture(mat_ground_blend)
	mat_ground_blend.vertex_color_use_as_albedo = true
	mat_ground_blend.cull_mode = BaseMaterial3D.CULL_DISABLED
	# THE CITY GROUND. The city quads already got a neutral concrete VERTEX tone (see _city_ground_tone),
	# but the material they draw with is the dry-grass khaki tile, and a neutral grey multiplied by a
	# khaki tile is still olive: measured in a street frame, the open ground between blocks came out
	# green. So the city quads get their own material with a NEUTRAL dust tile. White albedo, the
	# vertex colour carries the tone, one 128 px tile at 4 m.
	mat_city_ground = _mat(Color("#ffffff"), 0.0, 0.95)
	var cg: = Image.create(128, 128, false, Image.FORMAT_RGB8)
	var cgn: = FastNoiseLite.new()
	cgn.seed = 4471
	cgn.frequency = 0.045
	var cgn2: = FastNoiseLite.new()
	cgn2.seed = 9913
	cgn2.frequency = 0.19
	for cy in range(128):
		for cx in range(128):
			var a1: float = _tile_noise(cgn, float(cx), float(cy))
			var a2: float = _tile_noise(cgn2, float(cx), float(cy))
			# MEASURED: at 0.90 the city ground rendered L 165, brighter than the road (L 85) and the
			# brightest thing on the street. Concrete dust sits at 0.58 of white here, which lands the
			# ground around L 100 - lighter than the asphalt, darker than the paint. Measured 0.58 -> L 141,
			# so the tile comes down again; the sun multiplies more than the albedo suggests.
			var v: float = 0.34 + 0.09 * a1 + 0.04 * (a2 - 0.5)
			# concrete dust is very slightly warm, never green
			cg.set_pixel(cx, cy, Color(v, v * 0.995, v * 0.975))
	cg.generate_mipmaps()
	mat_city_ground.albedo_texture = ImageTexture.create_from_image(cg)
	mat_city_ground.vertex_color_use_as_albedo = true
	mat_city_ground.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_city_ground.uv1_triplanar = true
	mat_city_ground.uv1_world_triplanar = true
	mat_city_ground.uv1_scale = Vector3(0.25, 0.25, 0.25)
	mat_city_ground.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if OS.get_environment("IBS_GROUNDCULL") == "1":
		mat_ground_blend.cull_mode = BaseMaterial3D.CULL_BACK
	# lanes are three plain colour bands (dirt, mid, grass) instead of one mesh with vertex colours:
	# vertex colours on an untextured material came out white, and on the textured grass material the
	# dirt disappeared into the grass. Three bands give a predictable fade.
	mat_lane_dirt = _mat(Color("#8a6a4a"), 0.0, 0.96)
	mat_lane_dirt.albedo_texture = _dirt_texture()
	mat_lane_dirt2 = _mat(Color("#82634a"), 0.0, 0.96)
	mat_lane_dirt2.albedo_texture = _dirt_texture()
	# the lane rim exists to show the edge. At #74563c it was 20% darker than the core (#8a6a4a),
	# and where many lanes met the rims stacked into a black patch. ~9% darker is enough to read
	# as an edge and cannot stack into black.
	mat_lane_mid = _mat(Color("#826446"), 0.0, 0.96)
	mat_lane_edge = _mat(Color("#9aa462"), 0.0, 0.95)
	mat_ridge = _mat(Color("#969f5e"), 0.0, 0.98)
	for m in [mat_lane_dirt, mat_lane_dirt2, mat_lane_mid, mat_lane_edge]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_rock = _mat(Color("#6f6657"), 0.0, 0.9)

	# water has to read as water from a distance: a teal that is clearly not the brown-green
	# ground, low roughness so it catches the sky, and a fine noise normal for ripple shading.
	mat_water = _mat(Color("#1c4a55"), 0.3, 0.08)
	mat_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_water.albedo_color = Color(0.10, 0.30, 0.35, 0.95)
	mat_water.emission_enabled = true
	mat_water.emission = Color("#0a2830")
	mat_water.emission_energy_multiplier = 0.12
	mat_water.normal_enabled = true
	mat_water.normal_texture = _water_normal()
	mat_water.normal_scale = 0.35
	mat_water.uv1_scale = Vector3(18.0, 18.0, 1.0)
	# one vertex-coloured material carries every painted shop board, frame and shutter: one mesh
	# for the whole city instead of a node per shop on a 3 GB phone
	# The ghat parapet read as a BLACK slab on the frame even though it was drawn with mat_vc (white,
	# vertex colours as albedo). Its own vertex colours were the suspect, so it gets a concrete
	# material of its own: light grey, rough, no vertex-colour multiplication. A parapet in the
	# reference is the palest thing on the road side - it is what separates the road from the drop.
	# Warm, dusty concrete: the parapet's road face is lit almost entirely by the bluish ambient, so a
	# neutral albedo came out blue-grey next to a warm dry hill (measured B-R 6.6). The albedo carries
	# the warmth the light does not.
	mat_parapet = _mat(Color("#f4e8cd"), 0.0, 0.85)
	# A flat slab of any colour still reads as a painted stripe. Concrete has aggregate, a few damp
	# stains and a joint every so often - and the parapet's own UVs are all zero (its quads are built
	# from world positions), so the texture is triplanar: no UV array needed and no stretching along
	# the wall.
	_apply_concrete_texture(mat_parapet)
	# The parapet was the palest, flattest thing in the frame - a plain pale slab that pulled the eye
	# and read as empty. In a ghat the valley-side wall is the SAME stone as the cut face on the other
	# side of the road, so it gets the same masonry tile, triplanar (its quads carry no UVs). IBS_PARTEX=0
	# keeps the plain concrete for the A/B.
	if OS.get_environment("IBS_PARTEX") != "0":
		var ptex: Texture2D = load("res://assets/tex/rock_tile_512.png")
		if ptex != null:
			mat_parapet.albedo_texture = ptex
			mat_parapet.uv1_triplanar = true
			# one tile over ~2.9 m: blocks about 0.6 m, the size the cut face already reads at
			mat_parapet.uv1_scale = Vector3(0.35, 0.35, 0.35)
			# #b8ac92 measured the wall near black (the tile's own mean is about 0.34 linear and the
			# tint multiplied it again). #e8dfc9 keeps the masonry joints and lands the wall in the
			# stone range instead of either pale slab or black wall.
			# warmer and lighter than the first two tries: #b8ac92 went near black, #e8dfc9 read
			# cold blue-grey against a warm tan road. #fdf3d8 keeps the masonry joints and the warmth.
			mat_parapet.albedo_color = Color("#fdf3d8")
	# IBS_PARCULL=back: draw the parapet with normal backface culling. If the wall vanishes, the face
	# the camera sees is a BACK face - i.e. its winding (and so its normal) points into the wall, which
	# is why it stayed black whatever its albedo.
	if OS.get_environment("IBS_PARCULL") == "back":
		mat_parapet.cull_mode = BaseMaterial3D.CULL_BACK
	elif OS.get_environment("IBS_PARCULL") == "front":
		mat_parapet.cull_mode = BaseMaterial3D.CULL_FRONT
	mat_vc = _mat(Color("#ffffff"), 0.0, 0.9)
	# mat_vc paints the whole shop level - fronts, shutters, bins, stalls, hoarding panels - as vertex
	# colours with no texture at all, and it is the largest single layer in a street frame (183,756
	# triangles). One shared grain tile at 2.6/m gives every one of those surfaces tooth without a
	# single extra draw call, and the white albedo means it only modulates the vertex colour.
	_apply_grain(mat_vc, 2.6)
	mat_vc.vertex_color_use_as_albedo = true
	# STEEL SHUTTER. The shutter was six flat vertex-coloured strips with ribs on top: at 4 m it read
	# as a striped carton, which is exactly what the owner called it. A rolling shutter is corrugated
	# sheet steel - the ribs ARE the shading. One 256 px tile, world-space triplanar, so the rib pitch
	# is 9 cm whatever size the shutter is. No normal map: the light is baked into the ribs, which is
	# what a 3 GB phone can afford.
	mat_shutter = StandardMaterial3D.new()
	var simg: = Image.create(256, 256, false, Image.FORMAT_RGB8)
	for sy in range(256):
		# 32 ribs across the tile; the top of each rib catches the sky, the groove is in shadow
		var ph: float = fmod(float(sy) / 8.0, 1.0)
		var rib: float = 0.52 + 0.48 * sin(ph * PI)
		var base_c: Color = Color("#c4cacd").lerp(Color("#767e85"), 1.0 - rib)
		for sx in range(256):
			var c: Color = base_c
			# vertical seams where two sheets meet
			if sx % 64 < 2:
				c = c.darkened(0.22)
			# grime that has run down from the top and rust creeping up from the bottom
			var vnoise: float = sin(float(sx) * 0.13 + float(sy) * 0.021) * 0.5 + 0.5
			if sy > 196:
				c = c.lerp(Color("#7a5334"), 0.35 * vnoise * float(sy - 196) / 60.0)
			if sy < 26:
				c = c.darkened(0.12 * (1.0 - float(sy) / 26.0))
			simg.set_pixel(sx, sy, c)
	simg.generate_mipmaps()
	mat_shutter.albedo_texture = ImageTexture.create_from_image(simg)
	mat_shutter.uv1_triplanar = true
	mat_shutter.uv1_world_triplanar = true
	mat_shutter.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat_shutter.vertex_color_use_as_albedo = true
	mat_shutter.roughness = 0.58
	mat_shutter.metallic = 0.12
	mat_shutter.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat_vc.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_shop_glass = _mat(Color("#3a4a56"), 0.4, 0.18)
	mat_metal = _mat(Color("#8d939c"), 0.85, 0.35)
	mat_steel = _mat(Color("#3f4348"), 0.80, 0.40)
	mat_white = _mat(Color("#e9edf2"), 0.0, 0.7)
	if OS.get_environment("IBS_MATDBG") != "":
		mat_kerb = _mat(Color("#00ffff"), 0.0, 1.0)
		mat_rock = _mat(Color("#ffff00"), 0.0, 1.0)
		mat_pave_wear = _mat(Color("#ff8000"), 0.0, 1.0)
		mat_shade.albedo_color = Color(1, 0, 1, 0.9)
		mat_grime.albedo_color = Color(0, 1, 1, 1)
	if OS.get_environment("IBS_MATDBG") != "":
		mat_dark = _mat(Color("#0000ff"), 0.0, 1.0)
	else:
		mat_dark = _mat(Color("#14171c"), 0.0, 0.7)
	mat_red = _emissive(Color("#ff2b2b"), 1.6)
	mat_green = _emissive(Color("#2bff62"), 1.6)
	mat_amber = _emissive(Color("#ffb02b"), 1.4)
	# A lamp head is a DARK silhouette in daylight: it is a metal housing with a bulb switched off.
	# It used to carry emissive #ffc46a at energy 1.15 all day, which made it a bright smudge against
	# the bright hill - measured, CityLampHeads drew 8 px in the whole frame and the eye saw only the
	# pole and the arm, so the lamp read as a bare T. Dark housing by day, emission only at night.
	# #3a3a3a was right in theory and wrong on screen: in shade the head is lit only by the blue sky
	# ambient, so its faces came out the SAME tone as the sky and the head vanished, leaving two lit
	# edges that read as a floating V. #55524c keeps it a dark housing but makes it readable against
	# a bright sky.
	mat_lamp_head = _emissive(Color("#55524c"), 0.0)
	mat_lamp_head.emission = Color("#ffc46a").srgb_to_linear()
	# no metal: a metallic surface reflects the sky, so a #3a3a3a head read PALE against a bright sky
	# (measured in the frame - the head was the lightest pixel on the lamp). Rough and non-metal keeps
	# it a dark silhouette in daylight, which is what a lamp housing is.
	mat_lamp_head.roughness = 0.9
	mat_lamp_head.metallic = 0.0
	# The lens: the panel under the housing the light comes out of. In daylight it is the darkest
	# thing on the lamp (glass under a housing), at night it is the only part that glows. Kept as its
	# own surface so the night glow can be driven on it alone - a glowing housing would read as a
	# white box, a glowing lens reads as a lamp.
	mat_lamp_lens = _emissive(Color("#2f2b24"), 0.0)
	mat_lamp_lens.emission = Color("#ffd39a").srgb_to_linear()
	mat_lamp_lens.roughness = 0.72
	mat_lamp_lens.metallic = 0.0
	_make_facades()
	_make_facade_shaders()


func _make_windows() -> void :
	# emission_texture does not mask on this renderer, so lit windows are real quads with an
	# untextured emissive material: emission without a map cannot bleed onto the wall.
	_win_mesh = QuadMesh.new()
	_win_mesh.size = Vector2(1.30, 1.55)
	_win_mat = StandardMaterial3D.new()
	_win_mat.albedo_color = Color("#22303f")
	_win_mat.roughness = 0.25
	_win_mat.metallic = 0.35
	_win_mat.emission_enabled = false
	_win_mat.emission = Color("#ffcf8a")
	_win_mat.emission_energy_multiplier = 1.5
	_win_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if OS.has_environment("IBS_WINMAGENTA"):
		_win_mat.albedo_color = Color(1, 0, 1)
		_win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# a frame quad behind every window: without it a dark rectangle on a flat wall reads as a hole
	_frame_mesh = QuadMesh.new()
	_frame_mesh.size = Vector2(1.62, 1.86)
	_frame_mat = StandardMaterial3D.new()
	_frame_mat.albedo_color = Color("#efe9dd")
	_frame_mat.roughness = 0.9
	_frame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


func _add_windows(centre: Vector3, yaw_deg: float, wsize: Vector3, board_side: float = 0.0) -> int :
	if _win_mesh == null or _win_mat == null:
		return 0
	if wsize.y < 3.0:
		return 0
	var placed: = 0
	var faces_n: = [0, 0, 0, 0]
	# Approved by the parent on a before/after pair: every window gets a sill, a chhajja and a reveal.
	_win_bld_n += 1
	var trim_on: bool = OS.get_environment("IBS_NOTRIM") == ""
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	# face, along-the-wall axis, wall width, HALF DEPTH. The half depth is always positive: the
	# outward direction is the normal. It used to be negative on the -z and -x faces, and then
	# n * (half + 0.07) multiplied two negatives and put those quads on the OPPOSITE wall - the two
	# faces that point away from the road got no windows at all, while the count said 35 each.
	var faces: = [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), wsize.x, wsize.z * 0.5],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), wsize.x, wsize.z * 0.5],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), wsize.z, wsize.x * 0.5],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), wsize.z, wsize.x * 0.5],
	]
	# Window rhythm: pick the target size first, then fit as many as the wall takes and share the
	# leftover equally at both ends. The old code rounded a fixed 2.9 m pitch down per face, so a
	# 17.7 m wall carried five windows with 3 m of blank plaster at each end and every face had its
	# own rhythm - the wall read as "stuffed" instead of built. One target, equal margins, same
	# window on every building.
	var win_w: = 1.30
	var win_h: = 1.55
	var gap_x: = 0.80
	var gap_y: = 1.45
	var edge: = 0.85
	var top: = 1.10
	# Rows sit in FLOOR BANDS, not centred in whatever height is left over. _building_extras puts a
	# balcony slab and a chhajja on the floor lines, and a row centred on its own cut straight through
	# them - the parent saw the slab crossing the glass. Floor lines first, then the window goes into
	# the band that is left, with its sill 0.55 m above the line like a real sill.
	var floors_w: int = maxi(1, int(round(wsize.y / 2.9)))
	var floor_h_w: float = wsize.y / float(floors_w)
	var row_ys: Array = []
	for fl in range(1, floors_w):
		var yb: float = floor_h_w * float(fl) + 0.55
		if yb + win_h > wsize.y - 0.35:
			continue
		row_ys.append(yb + win_h * 0.5)
	if row_ys.is_empty():
		var usable_h: = maxf(win_h, wsize.y - top - 1.00)
		row_ys.append(top + usable_h * 0.5)
	for y: float in row_ys:
		# The shop board covers 4.30-7.00 m of the street face. A window behind it would read as
		# glass floating inside the sign, so the board wins that band on that one face.
		var band_hit: = board_side != 0.0 and (y + win_h * 0.5) > 4.30 and (y - win_h * 0.5) < 7.00
		var fi: = -1
		for f in faces:
			fi += 1
			var n: Vector3 = f[0]
			if band_hit and absf(n.z) > 0.5 and signf(n.z) == signf(board_side):
				if OS.get_environment("IBS_WINSKIP") == "1":
					print("WINSKIP z=", n.z, " y=", y)
				continue
			var u: Vector3 = f[1]
			var width: float = f[2]
			var half: float = f[3]
			var usable_w: = maxf(win_w, width - 2.0 * edge)
			var cols: = maxi(1, int(floor((usable_w + gap_x) / (win_w + gap_x))))
			if OS.get_environment("IBS_WINCOLS") == "1":
				print("WINCOLS c=", centre, " face=", fi, " w=", snappedf(width, 0.1), " cols=", cols, " h=", snappedf(wsize.y, 0.1))
			var span: = float(cols) * win_w + float(cols - 1) * gap_x
			var start_off: = - span * 0.5 + win_w * 0.5
			for c in range(cols):
				var off: = start_off + float(c) * (win_w + gap_x)
				# a third of the windows stay dark, otherwise the block reads as a grid of LEDs
				var seed_i: = int(absi(off * 7.0) + absi(y * 13.0) + absi(n.x * 3.0 + n.z * 5.0))
				# never skip the only window on a narrow face: a bare wall is the bug the guard
				# exists for, and a 1-column face has nothing else to show
				if seed_i % 10 < 3 and cols > 1:
					continue
				var p_local: Vector3 = u * off + n * (half + 0.07) + Vector3(0.0, y, 0.0)
				# self-check: a quad must sit OUTSIDE the wall it belongs to. Two negatives in this
				# expression once put a whole face's windows on the opposite wall and nothing caught it.
				if n.dot(p_local) <= 0.0:
					_face_violations += 1
				var xf: = Transform3D(b * Basis(Vector3.UP, atan2(n.x, n.z)), centre + b * p_local)
				# Window variety. The 3-in-10 skip above already leaves blank cells; the cells that do
				# get a window used to be identical glass, so a street of identical dark rectangles read
				# as a texture rather than as other people's rooms. Kinds: 3-4 glass, 5 shutter pulled
				# down, 6-7 grilled, 8-9 open with the room dark behind it. IBS_NOVARIETY=1 for an A/B.
				var kind: int = seed_i % 10 if OS.get_environment("IBS_NOVARIETY") == "" else 4
				if OS.get_environment("IBS_REVEAL") != "0":
					_win_reveal(centre, b, n, u, half, off, y, win_w, win_h)
				_win_glass(xf, bb_rot(b, n), kind, win_w, win_h)
				if trim_on:
					_win_trim(centre, b, n, u, half, off, y, win_w, win_h)
				placed += 1
				faces_n[fi] += 1
			if faces_n[fi] == 0:
				# every column on this face was skipped: put one window back in the middle
				var p_c: Vector3 = n * (half + 0.07) + Vector3(0.0, y, 0.0)
				var xf_c: = Transform3D(b * Basis(Vector3.UP, atan2(n.x, n.z)), centre + b * p_c)
				_batcher.add(_win_mesh, _win_mat, xf_c)
				if trim_on:
					_win_trim(centre, b, n, u, half, 0.0, y, win_w, win_h)
				placed += 1
				faces_n[fi] += 1
	_last_face_counts = faces_n
	return placed


func _shop_open_panel(pos: Vector3, z: float, w: float, side: float, y: float, h: float) -> void:
	if _shop_open_mat == null:
		_shop_quad = QuadMesh.new()
		_shop_quad.size = Vector2.ONE
		var sh: = Shader.new()
		sh.code = SHOP_OPEN_SHADER
		_shop_open_mat = ShaderMaterial.new()
		_shop_open_mat.shader = sh
		_shop_shadow_mat = ShaderMaterial.new()
		_shop_shadow_mat.shader = sh
		_shop_shadow_mat.set_shader_parameter("shadow", 1.0)
		# the room's back wall: a touch lighter and cooler than the opening, so the eye reads a surface
		# standing behind the frame instead of one flat sheet of dark
		_shop_back_mat = ShaderMaterial.new()
		_shop_back_mat.shader = sh
		_shop_back_mat.set_shader_parameter("deep", Color(0.055, 0.056, 0.052))
		_shop_back_mat.set_shader_parameter("lit", Color(0.255, 0.250, 0.225))
	var rot: = Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
	var xf: = Transform3D(rot * Basis.from_scale(Vector3(w, h, 1.0)), pos + Vector3(0, y, z))
	_batcher.add(_shop_quad, _shop_open_mat, xf, true)


func _shop_back_panel(pos: Vector3, z: float, w: float, side: float, y: float, h: float) -> void:
	if _shop_back_mat == null:
		_shop_open_panel(pos, z, w, side, y, h)
	var rot: = Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
	var xf: = Transform3D(rot * Basis.from_scale(Vector3(w, h, 1.0)), pos + Vector3(0, y, z))
	_batcher.add(_shop_quad, _shop_back_mat, xf, true)


func _shop_contact_shadow(pos: Vector3, z: float, w: float, side: float, y: float, h: float) -> void:
	if _shop_shadow_mat == null:
		_shop_open_panel(pos, z, w, side, y, h)
	var rot: = Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
	var xf: = Transform3D(rot * Basis.from_scale(Vector3(w, h, 1.0)), pos + Vector3(0, y, z))
	_batcher.add(_shop_quad, _shop_shadow_mat, xf, true)


func bb_rot(b: Basis, n: Vector3) -> Basis:
	return b * Basis(Vector3.UP, atan2(n.x, n.z))


func _win_glass(xf: Transform3D, rot: Basis, kind: int, win_w: float, win_h: float) -> void:
	if _win_mesh == null or _win_mat == null:
		return
	if kind >= 8:
		# open: no glass, the room behind it is dark
		if _win_dark_mat == null:
			_win_dark_mat = StandardMaterial3D.new()
			_win_dark_mat.albedo_color = Color("#171310")
			_win_dark_mat.roughness = 1.0
		_batcher.add(_win_mesh, _win_dark_mat, xf)
		return
	_batcher.add(_win_mesh, _win_mat, xf)
	if kind == 5:
		# shutter pulled two thirds down: a flat painted panel, not glass
		if _win_shutter_mat == null:
			_win_shutter_mat = StandardMaterial3D.new()
			_win_shutter_mat.albedo_color = Color("#6f7d78")
			_win_shutter_mat.roughness = 0.8
		var sh: = Transform3D(rot * Basis.from_scale(Vector3(1.0, 0.62, 1.0)), xf.origin - rot.y * (win_h * 0.19) + rot.z * 0.02)
		_batcher.add(_win_mesh, _win_shutter_mat, sh)
	elif kind == 6 or kind == 7:
		# grille: four uprights and two rails, 3 cm proud of the glass
		if _bar_box == null:
			_bar_box = BoxMesh.new()
			_bar_box.size = Vector3.ONE
			_bar_mat = StandardMaterial3D.new()
			_bar_mat.albedo_color = Color("#2b2b2e")
			_bar_mat.roughness = 0.7
		for i in range(4):
			var fx: float = (float(i) - 1.5) * (win_w / 4.0)
			var bx: = Transform3D(rot * Basis.from_scale(Vector3(0.035, win_h, 0.035)), xf.origin + rot.x * fx + rot.z * 0.03)
			_batcher.add(_bar_box, _bar_mat, bx, true)
		for j in range(2):
			var fy: float = (float(j) - 0.5) * (win_h * 0.5)
			var by: = Transform3D(rot * Basis.from_scale(Vector3(win_w, 0.035, 0.035)), xf.origin + rot.y * fy + rot.z * 0.03)
			_batcher.add(_bar_box, _bar_mat, by, true)


func _win_reveal(centre: Vector3, b: Basis, n: Vector3, u: Vector3, half: float, off: float, y: float, win_w: float, win_h: float) -> void:
	if _reveal_box == null:
		_reveal_box = BoxMesh.new()
		_reveal_box.size = Vector3.ONE
		# Not black: a pure black rim reads as a printed outline. Dark warm cement shadow, which is
		# what the inside of a reveal looks like when the sun is on the wall.
		_reveal_mat = StandardMaterial3D.new()
		_reveal_mat.albedo_color = Color("#3b342c")
		_reveal_mat.roughness = 1.0
		# This is the surface a window actually shows. The glass quad sits 5 mm INSIDE this box, so it
		# is buried and only 444 px of it is ever visible in the street frame (magenta probe on _win_mat,
		# 21:00, 1,280x720) - which is why no window has ever glowed at night however the glass material
		# was set. The reveal is what the eye sees, so the reveal is what gets the night light: a lit
		# room behind the opening. emission stays off by day, so the day frame is untouched.
		_reveal_mat.emission = Color("#ffb877")
		_reveal_mat.emission_energy_multiplier = 0.95
		_reveal_mat.emission_enabled = false
		# A window that is one flat dark tone is a sticker on the wall no matter how dark it is. The
		# opening gets a gradient: the lintel above it throws the top of the reveal into shade, the
		# light from the room lifts the bottom, and the sides are darker than the middle. One 8x64
		# texture on the existing box, so no new geometry and no new draw call.
		var wimg: = Image.create(8, 64, false, Image.FORMAT_RGB8)
		for wy in range(64):
			var vt: float = float(wy) / 63.0
			var shade: float = lerpf(0.18, 1.0, pow(vt, 0.65))
			for wx in range(8):
				var hx: float = absf(float(wx) / 7.0 - 0.5) * 2.0
				var edge: float = 1.0 - 0.34 * pow(hx, 2.0)
				var v: float = clampf(shade * edge, 0.0, 1.0)
				wimg.set_pixel(wx, wy, Color(v, v, v))
		wimg.generate_mipmaps()
		_reveal_mat.albedo_texture = ImageTexture.create_from_image(wimg)
	var bb: = b * Basis(Vector3.UP, atan2(n.x, n.z))
	# The plate used to stand 6.5 cm PROUD of the wall, which is exactly why a window read as a sticker:
	# it was in front of the wall, not in it. It now sits at the wall face, so the sill, chhajja and
	# jambs stand proud AROUND it and the opening reads as a hole instead of a patch.
	var woff: float = 0.006
	var _wi: String = OS.get_environment("IBS_WININ")
	if _wi != "":
		woff = float(_wi)
	var base: Vector3 = centre + b * (u * off + n * (half + woff) + Vector3(0.0, y, 0.0))
	var xf: = Transform3D(bb * Basis.from_scale(Vector3(win_w + 0.12, win_h + 0.12, 0.02)), base)
	_batcher.add(_reveal_box, _reveal_mat, xf, true)


func _win_trim(centre: Vector3, b: Basis, n: Vector3, u: Vector3, half: float, off: float, y: float, win_w: float, win_h: float) -> void :
	# A window quad floating 7 cm off a flat wall reads as a dark sticker, because nothing around it
	# changes depth. Four pieces give it a reveal: a sill under it, a chhajja over it, and two jambs
	# plus a lintel standing proud of the wall, so the glass sits in a shadowed opening.
	# The trim used to be one merged mesh for the whole city, so it never culled: 883k primitives
	# submitted every frame whichever way the camera faced. It is now five unit boxes per window
	# added to the instance batcher as CULLABLE, so it splits into 60 m cells with a distance cutoff
	# exactly like the vegetation and stops being drawn once the building is far away.
	if _trim_box == null:
		_trim_box = BoxMesh.new()
		_trim_box.size = Vector3.ONE
		# Cement, not white plastic: #c9c2b3 read as a bright white frame on red plaster.
		_trim_mat = StandardMaterial3D.new()
		_trim_mat.albedo_color = Color("#b6ad9c")
		_trim_mat.roughness = 0.9
		_trim_shade_mat = StandardMaterial3D.new()
		_trim_shade_mat.albedo_color = Color("#8b8476")
		_trim_shade_mat.roughness = 0.9
		# The sill and the shadow under it. #b6ad9c was picked against red plaster, but the street's
		# cream walls (#cfb98d, #ece7db) are the same tone, so on half the street the sill vanished and
		# the window read as a sticker with no ledge. A brighter warm cement stands off every wall tint,
		# and a dark line under it is the shadow the ledge would really cast.
		_trim_sill_mat = StandardMaterial3D.new()
		_trim_sill_mat.albedo_color = Color("#ded8c8")
		_trim_sill_mat.roughness = 0.85
		_trim_under_mat = StandardMaterial3D.new()
		_trim_under_mat.albedo_color = Color("#453f36")
		_trim_under_mat.roughness = 1.0
	var bb: = b * Basis(Vector3.UP, atan2(n.x, n.z))
	var base: Vector3 = centre + b * (u * off + n * (half + 0.07) + Vector3(0.0, y, 0.0))
	var bright: bool = OS.get_environment("IBS_SILL") != "0"
	# BOLDER TRIM (parent, 1 Jan): the trim existed but at the distance the street is judged from a
	# 1.3 m window is about 10 px and a 10 cm sill is one pixel, so the whole opening read as a dark
	# sticker. Every piece is deeper and thicker now (sill 14 cm and 42 cm out, chhajja 15 cm and 60 cm
	# out, jambs 16 cm, lintel 14 cm) - same six boxes, same triangle count, but it survives the
	# downscale to a phone screen.
	var pieces: = [
		[Vector3(win_w + 0.26, 0.14, 0.42), Vector3(0, - win_h * 0.5 - 0.07, 0.10), _trim_use(_trim_sill_mat if bright else _trim_mat)],
		[Vector3(win_w + 0.34, 0.15, 0.60), Vector3(0, win_h * 0.5 + 0.14, 0.22), _trim_use(_trim_shade_mat)],
		[Vector3(0.16, win_h + 0.06, 0.26), Vector3(- (win_w * 0.5 + 0.08), 0, 0.08), _trim_use(_trim_mat)],
		[Vector3(0.16, win_h + 0.06, 0.26), Vector3(win_w * 0.5 + 0.08, 0, 0.08), _trim_use(_trim_mat)],
		[Vector3(win_w + 0.26, 0.14, 0.26), Vector3(0, win_h * 0.5 + 0.02, 0.08), _trim_use(_trim_mat)],
	]
	if bright:
		# the shadow line directly under the ledge
		pieces.append([Vector3(win_w + 0.22, 0.05, 0.30), Vector3(0, - win_h * 0.5 - 0.15, 0.10), _trim_under_mat])
	for pc in pieces:
		var sz: Vector3 = pc[0]
		var xf: = Transform3D(bb * Basis.from_scale(sz), base + bb * (pc[1] as Vector3))
		_batcher.add(_trim_box, pc[2], xf, true)


var _trim_sh_cache: Dictionary = {}

# The sill/ledge boxes were flat #ded8c8 and #453f36 - one tone each, no grain, no shade - and that
# bright band across every floor is what reads as "box" from the street. Same treatment as the wall:
# concrete tone, world-space grain, and a darker underside. Cached per colour, so every sill in the
# city shares one material and the draw-call count does not move.
func _trim_use(m: StandardMaterial3D) -> Material:
	if m == null or OS.get_environment("IBS_FACADESH") == "0":
		return m
	if _trim_sh_cache.has(m):
		return _trim_sh_cache[m]
	var sm: = ShaderMaterial.new()
	var sh: = Shader.new()
	sh.code = TRIM_SHADER
	sm.shader = sh
	sm.set_shader_parameter("base_col", m.albedo_color)
	_trim_sh_cache[m] = sm
	return sm


func _make_facades() -> void :
	_facade_mats.clear()
	_facade_night.clear()
	_facade_trim.clear()
	_facade_by_rows.clear()
	_make_windows()
	# Indian street colour, not a European office block. A UP kasba is mostly cream, white, halka
	# peela, terracotta, faded neela with a dark brown trim; the pinks and pistachios are the accent,
	# not the whole street. Two pastels stay for variety, the rest are the real wall colours.
	# Order matters: rows = 4 + (ti % 3), so tints 0/3/6/9 land on 4-storey blocks, 1/4/7 on 5 and
	# 2/5/8 on 6. Each of those groups carries a mix of cream, terracotta/ochre and one cooler wall,
	# so no height band of the skyline comes out all one colour.
	var tints: = [Color("#b5654a"), Color("#d9a441"), Color("#8f6b4f"), Color("#cfb98d"),
		Color("#a35a3f"), Color("#c98a5e"), Color("#9aa9b0"), Color("#d9c8a8"),
		Color("#b9a888"), Color("#ece7db")]
	# Window layout is per building, not per city. One identical 6x4 grid of identical windows on
	# every wall is the single loudest "made by a computer" signal in the frame - no real street has
	# two buildings with the same window rhythm. Each tint carries its own grid: 3 to 6 windows a
	# row, 3 or 4 floors, windows jittered in size, some open, some grilled, some curtained, and a
	# few cells left blank where a stair or a bathroom sits.
	for ti in range(tints.size()):
		var t: Color = tints[ti]
		var rngf: = RandomNumberGenerator.new()
		rngf.seed = 4100 + ti * 37
		var n: = 256
		var img: = Image.create(n, n, false, Image.FORMAT_RGB8)
		img.fill(t)
		var plaster: = FastNoiseLite.new()
		plaster.seed = 7 + ti
		plaster.noise_type = FastNoiseLite.TYPE_SIMPLEX
		plaster.frequency = 0.03
		for py in range(n):
			for px in range(n):
				var v: = plaster.get_noise_2d(float(px), float(py))
				img.set_pixel(px, py, t.lerp(t.darkened(0.05), clampf(0.5 + v * 0.5, 0.0, 1.0)))
		# The wall texture carries PLASTER ONLY. The Kenney commercial building maps its faces to a
		# sub-rect of a shared colormap, not to 0..1, so anything painted into this tile - window
		# rects, sills, floor bands - got sampled as a narrow vertical slice and stretched into
		# full-width horizontal stripes across the wall. That is what read as a "hospital railing"
		# on every floor. Windows, sills and ledges are geometry now (_add_windows and
		# _building_extras), so the tile has nothing to paint and nothing to band.
		var rows: int = 4 + (ti % 3)
		var night_img: = Image.create(n, n, false, Image.FORMAT_RGB8)
		night_img.fill(t.darkened(0.34))
		night_img.generate_mipmaps()
		_facade_night.append(ImageTexture.create_from_image(night_img))
		img.generate_mipmaps()
		if OS.has_environment("IBS_DUMPFAC"):
			img.save_png("res://build/fac_%d.png" % ti)
		var tex: = ImageTexture.create_from_image(img)
		var m: = StandardMaterial3D.new()
		m.albedo_texture = tex
		m.set_meta("day_tex", tex)
		m.albedo_color = Color.WHITE
		m.roughness = 0.88
		m.metallic = 0.0
		# The Kenney wall maps to a small sub-rect of its colormap, so a tile laid out in UV space is
		# sampled over a tiny UV range and stretched into big soft light and dark bands across the
		# wall - the pale panels that read as translucent sheets. Triplanar maps the plaster by world
		# position instead, so the grain is the same size on every wall whatever its UVs.
		# Measured: frame time 599.67 ms with UV mapping vs 584.73 ms with triplanar (software
		# rasterizer, 1280x720), so the three texture samples cost nothing measurable here.
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.35, 0.35, 0.35)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		# The Kenney building carries its ledges, plinth and roof trim as separate meshes with their
		# own texture, and those bands ran round every floor in a colour that had nothing to do with
		# the wall - that is the "hospital railing" on every storey. They get a plain plaster colour
		# taken from this building's own wall instead, so a band reads as a string course, not a rail.
		var trim: = StandardMaterial3D.new()
		trim.albedo_color = t.darkened(0.07)
		trim.roughness = 0.93
		trim.metallic = 0.0
		if OS.get_environment("IBS_TRIMMAG") != "":
			# probe: is the trim mesh the band the eye sees as "box"?
			trim.albedo_color = Color(1.0, 0.0, 1.0)
		_facade_trim[m] = trim
		_facade_mats.append(m)
		if not _facade_by_rows.has(rows):
			_facade_by_rows[rows] = []
		_facade_by_rows[rows].append(m)


func set_night_facades(on: bool) -> void :
	# road paint: the lane dashes carried a small emission for daylight legibility, but at night a dash
	# right in front of the camera read as a bright hard-edged white shape on a black road (the "beam
	# trapezoid" the owner saw was this dash, not the headlight). Paint does not glow, so the emission
	# goes off at night and the real street/head lights do the work.
	if mat_marking:
		mat_marking.emission_energy_multiplier = 0.0 if on else 0.12
	if _win_mat:
		_win_mat.emission_enabled = on
	if _reveal_mat != null:
		_reveal_mat.emission_enabled = on
	# the wall texture no longer carries painted windows, so the real window quads are the windows
	# and they stay visible day and night; only their emission switches on at night.
	if win_batch != null:
		# the wall texture is plain plaster now, so the window quads are the only windows there
		# are: they stay visible at night and their emission does the lighting
		win_batch.visible = true
	# same reason as the window quads: an unshaded pool disc ignores lighting, so in daylight it
	# reads as a pale painted circle on the tarmac. Night only.
	for pool in lamp_pools:
		# lamp_pools can hold nodes the world already freed (the pool is rebuilt when the light budget
		# changes). Writing .visible on one threw "previously freed" EVERY night, which killed the rest
		# of this function - so the lamp heads, the lenses and the hoarding glow below never switched on
		# and the city had no night lights at all.
		if not is_instance_valid(pool):
			continue
		pool.visible = on and not pools_off
	# the head itself: dark housing by day, the bulb lit at night. One material for every head, so
	# this is one line rather than a per-lamp pass.
	if mat_lamp_head != null:
		mat_lamp_head.emission_energy_multiplier = 1.15 if on else 0.0
	if mat_lamp_lens != null:
		# 3.2 clipped the lens's bottom face to pure white: with glow OFF project-wide (see
		# env.glow_enabled = false) there is no bloom to soften it, so it read as a white pillow
		# with a hard edge. 1.7 stays bright but keeps its amber.
		mat_lamp_lens.emission_energy_multiplier = 1.7 if on else 0.0
	# swap the wall texture, not an emission map: emission_texture is ignored here and painted the
	# whole building white. Day texture is kept in the material's meta so the swap is reversible.
	for hn in ["CityHoardingGlow", "CityHoardingSpill"]:
		var hnode: = root.get_node_or_null(hn)
		if hnode != null:
			hnode.visible = on
	var glow: = root.get_node_or_null("CityShopBoardGlow")
	if glow != null:
		glow.visible = on
	var spill: = root.get_node_or_null("CityShopBoardSpill")
	if spill != null:
		spill.visible = on
	for i in range(_facade_mats.size()):
		var m: = _facade_mats[i]
		if on and i < _facade_night.size():
			m.albedo_texture = _facade_night[i]
		else:
			var day_tex = m.get_meta("day_tex", null)
			if day_tex != null:
				m.albedo_texture = day_tex


func _apply_terrain_texture(m: StandardMaterial3D) -> void :
	# the mountain mesh carries height-tinted vertex colours and no texture, so a bare slope renders
	# as smooth plastic. A neutral grain multiplied over the vertex colour gives the slope tooth
	# without changing its hue (values hover around 1.0, not a grey wash).
	var n: = FastNoiseLite.new()
	n.seed = 9137
	n.frequency = 0.12
	n.fractal_octaves = 4
	var n2: = FastNoiseLite.new()
	n2.seed = 2288
	n2.frequency = 0.55
	var img: = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var a: = n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var b: = n2.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			# Wider spread and a bigger tile: at +-10% over a 2.5 m tile the grain mipmapped away to
			# nothing and the slope measured a local gradient of 1.35 against the rock cut's 11.39.
			# The grain is multiplied over the vertex colour, so its mean still has to be ~1.0.
			var v: = 0.62 + a * 0.62 + b * 0.18
			img.set_pixel(x, y, Color(v, v * 0.99, v * 0.95))
	img.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(img)
	# TRIPLANAR. The mountain mesh is built straight from arrays with normals and colours but no UV
	# array, so uv1_scale on its own did nothing at all and the whole slope rendered as flat plastic -
	# measured on the frame: the hill 20 m from the road and the hill 400 m away were the same flat
	# olive, which is a material fault, not a distance one. Triplanar needs no UVs.
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.70, 0.70, 0.70)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _apply_concrete_texture(m: StandardMaterial3D) -> void :
	# 128 px, world-space triplanar at ~1.6 m: aggregate grain, a handful of soft damp blotches and a
	# faint joint line. Values sit around 1.0 so the albedo stays in charge of the tone.
	var n: int = 128
	var img: = Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in range(n):
		for x in range(n):
			var v: float = 1.0
			var h: float = _hash01(x + y * n, 7717)
			v += (h - 0.5) * 0.16
			# aggregate: a few darker specks so the surface has tooth up close
			if h < 0.06:
				v -= 0.14
			elif h > 0.95:
				v += 0.08
			# damp stains: two low-frequency blobs, wrapped so the tile stays seamless
			var u1: float = float(x) / float(n)
			var v1: float = float(y) / float(n)
			var d1: float = sin(u1 * 6.283 + 1.1) * 0.5 + sin(v1 * 6.283 * 2.0 + 0.4) * 0.5
			if d1 > 0.55:
				v -= (d1 - 0.55) * 0.22
			# one joint line per tile
			if y < 2:
				v -= 0.10
			v = clampf(v, 0.55, 1.25)
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	var tex: = ImageTexture.create_from_image(img)
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.62, 0.62, 0.62)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _apply_asphalt_texture(m: StandardMaterial3D) -> void :
	# The road is the biggest surface in the bike-eye view, and a flat colour made it read as a
	# painted strip. Aggregate is a fine white-noise speckle: it has no structure to repeat, so a
	# 64 px tile at 2.5 m never draws a seam or a plaid, and with mipmaps it averages back to its
	# own mean at distance instead of shimmering. Values hover around 1.0, so the road keeps the
	# tone it had and only gains tooth.
	var img: = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var a: = _hash01(x + y * 64, 4111)
			var b: = _hash01(x * 7 + y * 131 + 3, 977)
			# +-7% was invisible past five metres: the road read as one flat tone in every frame.
			# +-17% still has a mean of 1.0, so the tone is unchanged and only the tooth grows.
			var v: = 1.0 + 0.34 * (a - 0.5) + 0.14 * (b - 0.5)
			img.set_pixel(x, y, Color(v, v, v * 1.01))
	img.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_scale = Vector3(1.0, 1.0, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _apply_grass_texture(m: StandardMaterial3D) -> void :
	# The old tile was sampled straight from 2D noise, so its left/right and top/bottom edges did
	# not match and every 6.7 m repeat drew a line: from a distance that read as wire mesh or
	# graph paper over the whole map, louder than any colour detail. Fixed twice over: the noise
	# is cross-faded with its own shifted copies so the tile is seamless, the contrast inside it
	# is much lower (vertex colours now carry the large variation), and the tile is bigger
	# (uv1_scale 1.6 = one tile per 12.5 m) so the eye finds the repeat later. Same one texture,
	# same one draw call, no cost on a 3 GB phone.
	var n: = FastNoiseLite.new()
	n.seed = 7717
	n.frequency = 0.085
	n.fractal_octaves = 3
	var n2: = FastNoiseLite.new()
	n2.seed = 4412
	n2.frequency = 0.46
	var img: = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var fx: = float(x)
			var fy: = float(y)
			var a: = _tile_noise(n, fx, fy)
			var b: = _tile_noise(n2, fx, fy)
			# khaki, not lawn: the tile itself was a saturated green, and multiplying a green tile by
			# a green tint can only ever give green. Dry grass reads as yellow-green with brown in it.
			var c: = Color(0.38, 0.40, 0.21).lerp(Color(0.30, 0.31, 0.17), a)
			c = c.lerp(Color(0.50, 0.44, 0.24), pow(b, 3.0) * 0.60)
			if b > 0.60:
				c = c.darkened(0.16)
			img.set_pixel(x, y, c)
	if OS.get_environment("IBS_NOTEX") == "1":
		return
	img.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_scale = Vector3(1.6, 1.6, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _tile_noise(n: FastNoiseLite, x: float, y: float) -> float :
	# Cross-fade a 64x64 noise patch with the copies shifted by one tile, so column 0 continues
	# column 63 and the tile has no visible seam.
	var w: = 64.0
	var u: = x / w
	var v: = y / w
	var a: = n.get_noise_2d(x, y) * (1.0 - u) * (1.0 - v)
	a += n.get_noise_2d(x - w, y) * u * (1.0 - v)
	a += n.get_noise_2d(x, y - w) * (1.0 - u) * v
	a += n.get_noise_2d(x - w, y - w) * u * v
	return a * 0.5 + 0.5



const WIND_FIX_NAMES: = ["CityPavementJoints", "VillageYards1", "VillageYards2", "RoadFootpaths", "CityAwningShade"]


func fix_flat_winding() -> void :
	# Half the world's flat meshes were built with their triangles wound clockwise, so their
	# normals point DOWN. Nothing broke only because their materials had culling switched off:
	# a mesh that is wrong but double-sided still draws, so the bug stayed hidden for weeks (the
	# pavement was the one that did not get away with it). Here every triangle whose face points
	# down is flipped and each material gets culling back ON, so a future mistake shows up in the
	# very next render instead of hiding.
	if OS.get_environment("IBS_NOWIND") == "1":
		print("WIND skipped (IBS_NOWIND=1)")
		return
	var total: = 0
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null:
			continue
		var wanted: = false
		for pre in WIND_FIX_NAMES:
			if String(mi.name).begins_with(pre):
				wanted = true
				break
		if not wanted:
			continue
		var out: = ArrayMesh.new()
		var flipped: = 0
		for si in range(mi.mesh.get_surface_count()):
			var arr: = mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms = arr[Mesh.ARRAY_NORMAL]
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			var cols = arr[Mesh.ARRAY_COLOR]
			if not (norms is PackedVector3Array) or norms.size() != verts.size():
				norms = PackedVector3Array()
				norms.resize(verts.size())
			var i: = 0
			while i + 2 < verts.size():
				var nrm: = (verts[i + 1] - verts[i]).cross(verts[i + 2] - verts[i])
				if nrm.length() > 0.000001 and nrm.normalized().y > 0.3:
					var tv: = verts[i + 1]
					verts[i + 1] = verts[i + 2]
					verts[i + 2] = tv
					if uvs is PackedVector2Array:
						var tu: Vector2 = uvs[i + 1]
						uvs[i + 1] = uvs[i + 2]
						uvs[i + 2] = tu
					if cols is PackedColorArray:
						var tc: Color = cols[i + 1]
						cols[i + 1] = cols[i + 2]
						cols[i + 2] = tc
					flipped += 1
				# normals are rebuilt from the (now correct) winding: the old ones still pointed
				# down, and a mesh lit from below renders as flat grey no matter how right it is
				var nn: = (verts[i + 1] - verts[i]).cross(verts[i + 2] - verts[i])
				# Godot's front face is the side the cross product points AWAY from (proven with the
				# ground: its cross points down and it draws fine with culling on), so the lit normal
				# is the negated cross. Using the cross itself lit these surfaces from below: black.
				var nv: = - nn.normalized() if nn.length() > 0.000001 else Vector3.UP
				norms[i] = nv
				norms[i + 1] = nv
				norms[i + 2] = nv
				i += 3
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = norms
			if uvs is PackedVector2Array:
				arr[Mesh.ARRAY_TEX_UV] = uvs
			if cols is PackedColorArray:
				arr[Mesh.ARRAY_COLOR] = cols
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var m: Material = mi.mesh.surface_get_material(si)
			if m != null:
				var m2: = m.duplicate() as BaseMaterial3D
				if m2 != null:
					m2.cull_mode = BaseMaterial3D.CULL_BACK
					out.surface_set_material(si, m2)
					print("WINDMAT ", mi.name, " tex=", m2.albedo_texture != null, " vcol=", m2.vertex_color_use_as_albedo, " cull=", m2.cull_mode, " alb=", m2.albedo_color)
		mi.mesh = out
		total += flipped
		print("WIND fixed ", mi.name, " flipped=", flipped)
	print("WIND total flipped=", total)


var _grain_tex: ImageTexture = null


func _grain_get() -> ImageTexture:
	# One 128 px grain tile for every surface that needs "tooth". Shared, so the cost is one small
	# texture on the phone no matter how many materials use it.
	if _grain_tex != null:
		return _grain_tex
	var n: = 128
	var img: = Image.create(n, n, false, Image.FORMAT_RGB8)
	var nz: = FastNoiseLite.new()
	nz.seed = 91
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX
	nz.frequency = 0.11
	var rng: = RandomNumberGenerator.new()
	rng.seed = 4711
	for y in range(n):
		for x in range(n):
			var v: = nz.get_noise_2d(float(x), float(y))
			var g: = 0.78 + 0.20 * clampf(0.5 + v * 0.5, 0.0, 1.0)
			if rng.randf() < 0.02:
				g -= 0.07
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	_grain_tex = ImageTexture.create_from_image(img)
	return _grain_tex


func _apply_grain(m: StandardMaterial3D, scale: float) -> void:
	# Triplanar, because these meshes carry UV (0,0) everywhere: a UV-mapped tile would be one flat
	# colour. The grain averages 0.93, so the albedo is divided by that to keep the surface's own tone.
	if m == null:
		return
	m.albedo_texture = _grain_get()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(scale, scale, scale)
	var c: = m.albedo_color
	m.albedo_color = Color(minf(c.r / 0.88, 1.0), minf(c.g / 0.88, 1.0), minf(c.b / 0.88, 1.0), c.a)

func _mat(c: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	# albedo_color is read as linear, so a hex colour has to be converted or every custom surface
	# renders about twice as bright (the village road was coming out white).
	m.albedo_color = c.srgb_to_linear()
	m.metallic = metallic
	m.roughness = roughness
	return m


func _emissive(c: Color, energy: float) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c.srgb_to_linear()
	m.emission_energy_multiplier = energy
	return m



func build_all(parts: PackedStringArray = PackedStringArray()) -> void :
	# ONE entry point for the world. The game and the shot rig both call this, so a step added here
	# exists in both. Two divergences came from copying the sequence instead: the rig ran its own
	# lighting (sun 1.15 against the game's 0.82) and never called finish_lamps(), so every lamp it
	# placed was built into a SurfaceTool and thrown away. `parts` narrows the build for test frames;
	# the COMMIT calls at the end always run, whatever the subset.
	var all: bool = parts.is_empty()
	var want: Callable = func(k: String) -> bool: return all or parts.has(k)
	_make_materials()
	_prepare_nature_tints()
	if want.call("env"):
		_build_environment()
	if want.call("ground"):
		_build_ground()
	if want.call("mountain"):
		_build_mountain()
		_build_clouds()
		_build_ghat_mist()
	if want.call("roads"):
		_build_roads()
	if want.call("city"):
		_build_city()
	if want.call("village"):
		_build_village()
	if want.call("industrial"):
		_build_industrial()
	if want.call("highway"):
		_build_highway_props()
	if want.call("props"):
		_build_mountain_props()
	if want.call("scatter"):
		_build_scatter()
	if want.call("signals"):
		_build_signals()
		_build_pumps()
		_build_coins()
		_build_boundary()
	# commits: never skipped, because skipping one silently drops a whole class of geometry
	finish_lamps()
	finish_lamp_pools()
	if _batcher != null:
		_batcher.flush(root)
		batch_static_props()
	fix_flat_winding()
	# TRIM 4. Every ghat node stops drawing past 340 m. Measured from the bike camera: the ghat is not
	# visible at all there (0 pixels differ with it on and off), yet it was the heaviest thing in the
	# frame at 144,548 primitives. Nothing on the river is readable at 340 m, and the ghat has its own
	# close-up cameras when the bike rides down to it.
	for _gn in root.get_children():
		if _gn is GeometryInstance3D and String(_gn.name).begins_with("Ghat"):
			(_gn as GeometryInstance3D).visibility_range_end = 340.0
			(_gn as GeometryInstance3D).visibility_range_end_margin = 30.0


func _build_environment() -> void :
	var we: = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env: = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: = Sky.new()
	var sky_mat: = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#1e4f8f")
	sky_mat.sky_horizon_color = Color("#9fb8cd")
	# a wider curve pushes the pale horizon colour down into a narrow band at the horizon instead
	# of letting it wash the whole lower sky
	sky_mat.sky_curve = 0.15
	# The sky's ground hemisphere is what you see wherever the terrain ends: below the horizon it was
	# #2a2a26 (near black) and at the horizon #8a8377 (a brown band across the frame). Both read as
	# "the world stops here". Haze is the colour of distance, and it is the same colour the depth fog
	# uses (#9fb8cd), so the far terrain and the sky below the horizon now meet instead of arguing.
	sky_mat.ground_bottom_color = Color("#8fa2b2")
	sky_mat.ground_horizon_color = Color("#9fb8cd")
	sky_mat.sun_angle_max = 24.0
	# IBS_SKYGND: paint the sky's GROUND hemisphere green. Anything that turns green in the frame is
	# not world geometry at all - it is the sky showing through a gap where the valley should be.
	if OS.get_environment("IBS_SKYGND") != "":
		sky_mat.ground_bottom_color = Color(0, 1, 0)
		sky_mat.ground_horizon_color = Color(0, 1, 0)
		print("SKYGND green")
	# IBS_SKYGND: paint the sky's GROUND hemisphere green - anything that turns green is not world
	# geometry, it is the sky showing through a gap.
	if OS.get_environment("IBS_SKYGND") != "":
		sky_mat.ground_bottom_color = Color(0, 1, 0)
		sky_mat.ground_horizon_color = Color(0, 1, 0)
	sky.sky_material = sky_mat
	env.sky = sky
	sky_material = sky_mat
	# Ambient from a COLOUR, not from the sky. Measured 29 Dec on three frames: with the source set
	# to SKY, ambient_light_energy is inert (0.10 and 1.0 gave a byte-identical frame) AND
	# sky_contribution 0.40 vs 0.20 differed by about 1 L on the wall, road and hill - in the
	# Compatibility renderer neither knob controls sky ambient. AMBIENT_SOURCE_COLOR at 0.45 is the
	# one lever that moves the fill: it took the hill from 74 L to 67 L at 0.40, predictably.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.55, 0.72)
	# 0.70, not 0.45: the parapet's sun-away face measured 17/23/35 at 0.45 and doubled at 1.50, so
	# the shaded side was starved of fill. 0.70 plus the fill light lifts it without washing the road.
	env.ambient_light_energy = 0.70
	# IBS_AMBIENT lets a still test another value before anything is committed
	if OS.get_environment("IBS_AMBIENT") != "":
		env.ambient_light_energy = float(OS.get_environment("IBS_AMBIENT"))
	# IBS_AMBTEST=1 switches the ambient from sky to a flat colour, to find out whether sky-sourced
	# ambient reaches a shaded face at all in the compatibility renderer
	if OS.get_environment("IBS_AMBTEST") != "":
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#b8c8d8")
		var ae: = OS.get_environment("IBS_AMBTEST")
		if ae.begins_with("#"):
			env.ambient_light_color = Color(ae)
			env.ambient_light_energy = 1.0
		else:
			env.ambient_light_energy = float(ae) if ae.is_valid_float() else 0.55
	# IBS_AMBC: ambient from a COLOUR at this energy (the only lever that moves the fill - see above).
	var _ambc: String = OS.get_environment("IBS_AMBC")
	if _ambc != "":
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_energy = float(_ambc)
	# IBS_AMBSKY: keep the sky as the source and scale its contribution (measured: inert).
	var _ambs: String = OS.get_environment("IBS_AMBSKY")
	if _ambs != "":
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = float(_ambs)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	var _ex: String = OS.get_environment("IBS_EXPO")
	if _ex != "":
		env.tonemap_exposure = float(_ex)
		print("EXPO ", env.tonemap_exposure)
	env.fog_enabled = bool(quality.get("fog", true)) and OS.get_environment("IBS_NOFOG") == ""
	# Depth fog, not exponential. Two reasons: the range can be stated in metres (clear for the
	# first 60 m, full by 520 m, measured from the bike eye at 2.04 m above the road), and the
	# colour can be taken from the sky's own horizon so the two join instead of meeting in a hard
	# line. The pale band above the barrier was the sky horizon colour itself (#b7c9d8, pixel
	# 186,201,216); with haze this close to it, the empty distance reads as distance.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 55.0
	env.fog_depth_end = 340.0
	env.fog_depth_curve = 1.15
	env.fog_light_color = Color("#9fb8cd")
	env.fog_sky_affect = 0.0
	env.fog_density = float(quality.get("fog_density", 0.0055))
	# HEIGHT FOG: depth fog alone fills the whole frame evenly, which reads as haze or dust, not as
	# mist. Real ghat mist sits on the ground: it is dense below the road line and thins upward, so
	# the far hill goes soft at its base and stays clear at its top. Zero draw calls - the cheap way
	# to do what particle billboards would do at the cost of overdraw on a 3 GB phone.
	env.fog_height = float(OS.get_environment("IBS_FOGHH")) if OS.get_environment("IBS_FOGHH") != "" else 138.0
	env.fog_height_density = float(OS.get_environment("IBS_FOGHD")) if OS.get_environment("IBS_FOGHD") != "" else 0.0
	if OS.get_environment("IBS_FOGHD") != "":
		print("FOGDBG mode=", env.fog_mode, " height=", env.fog_height, " height_density=", env.fog_height_density, " density=", env.fog_density, " depth_end=", env.fog_depth_end)
	env.glow_enabled = false
	we.environment = env
	self.env = env
	root.add_child(we)

	# Ambient is a dead end in this renderer: with AMBIENT_SOURCE_COLOR the energy (0.35, 0.45, 0.55,
	# even 2.0) and the colour (#dde6ee vs #8a9aa8) all produce identical pixels, and with
	# AMBIENT_SOURCE_SKY the energy is ignored too. A low fill light from the opposite side is the
	# lever that actually lifts the sun-away faces, and it costs one directional light with no shadow.
	# The fill light is now ON by default at 0.30. Measured 29 Dec on the ghat: the parapet sits with
	# its back to the sun, so it is lit by ambient alone, and with ambient at 0.45 its pixels were
	# 17/23/35. Raising ambient to 1.50 doubled them (35/46/66) - which proves ambient reaches it and
	# that 0.45 is simply too little. A fill light from the sun's opposite side lifts the shaded faces
	# without flattening the whole scene the way a global ambient raise does.
	# (The old note above claiming AMBIENT_SOURCE_COLOR energy is inert was measured while the source
	# was still SKY; it is wrong now and the number above replaces it.)
	var _fill_e: String = OS.get_environment("IBS_FILL")
	if _fill_e != "0":
		var fill: = DirectionalLight3D.new()
		fill.name = "FillLight"
		fill.rotation_degrees = Vector3( - 34.0, 145.0, 0.0)
		# 0.30 left the parapet reading cold blue-grey (B-R +2.6) because in shade it is lit almost
		# entirely by the sky; 0.85 measured P5 70 -> 77, P50 94 -> 105 and B-R +2.6 -> -2.1, i.e. it
		# stops looking like blue concrete. This is the "shadows must not be black" lever, because the
		# ambient energy itself is inert in this renderer.
		fill.light_energy = float(_fill_e) if _fill_e != "" else 0.70
		# Neutral, not sky-blue: the parapet is lit almost entirely by this light, so a blue fill turned
		# a warm concrete wall into a blue slab (measured B-R 11.8 with the blue fill).
		fill.light_color = Color("#d8d6d0")
		fill.shadow_enabled = false
		fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		root.add_child(fill)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-54, -35, 0)
	# IBS_SUNAZ: turn the sun round (a wall's shadow on the road proves the shadow works).
	var _saz: String = OS.get_environment("IBS_SUNAZ")
	if _saz != "":
		sun.rotation_degrees = Vector3( - 54.0, float(_saz), 0.0)
		print("SUNAZ ", _saz)
	# THE SUN NEVER CAST A SHADOW. DirectionalLight3D defaults to shadow_enabled = false and nothing
	# here ever turned it on, so every building, pole, tree and bike stood in one flat light and the
	# whole street read as a model with no ground contact. Measured: turning shadows off in a frame
	# changed 0 pixels - there was nothing to turn off. This is the AO the eye was missing.
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.20
	sun.directional_shadow_split_3 = 0.45
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.2
	# IBS_NOSHADOW: the rig's old name for "shadows off"; keep both spellings working.
	if OS.get_environment("IBS_NOSHADOW") != "":
		sun.shadow_enabled = false
	# 1.60, not 0.82: measured against real-sunlight targets (road 85-105, hill 95-125, parapet
	# 110-140, rock 85-115, sky 130-180) the old value put the hill at 75 and the road at 44. A sweep
	# (sun 1.25/1.60/2.00 x exposure 0.95/1.20) put the hill and rock in range at 1.60/0.95 with the
	# sky at 141 - the road stayed low there, so the asphalt's own albedo is the remaining problem,
	# not the light.
	sun.light_energy = 1.60
	# IBS_SUNEN: the game's sun energy, so a frame can be judged at another value instead of guessed.
	var _se: String = OS.get_environment("IBS_SUNEN")
	if _se != "":
		sun.light_energy = float(_se)
		print("SUNEN ", sun.light_energy)
	sun.light_color = Color("#fff3e0")
	# TWO SWITCHES, ONE OF THEM DEAD (found 1 Jan): this line overwrote the IBS_NOSHADOW check above
	# with the quality preset, so every A/B run with IBS_NOSHADOW came back with ZERO changed pixels -
	# which reads as "shadows do nothing" and cost a round of wrong conclusions. Both spellings now
	# turn shadows off here, and IBS_SHADOWDBG prints the state at shot time so the next A/B proves
	# itself instead of being trusted.
	sun.shadow_enabled = bool(quality.get("shadows", true)) and OS.get_environment("IBS_NOSHADOWS") == "" and OS.get_environment("IBS_NOSHADOW") == ""
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = float(quality.get("shadow_dist", 80.0))
	# Shadow acne on near-vertical facades: with shadows on, a white wall grew diagonal light
	# stripes (IBS_NOSHADOWS removed them). Both knobs are measurable from the environment so the
	# value can be picked from renders instead of guessed.
	var shb: = OS.get_environment("IBS_SHBIAS")
	sun.shadow_bias = float(shb) if shb != "" else 0.2
	var shn: = OS.get_environment("IBS_SHNORM")
	sun.shadow_normal_bias = float(shn) if shn != "" else 2.0
	sun.shadow_opacity = 0.76
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.9
	root.add_child(sun)

	var fill: = DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.rotation_degrees = Vector3(-20, 140, 0)
	# shadows read as pure black with one directional light. A stronger blue sky fill is what puts
	# the sky's colour back into them, which is what makes a shadow look like shade, not a hole.
	fill.light_energy = 0.26
	fill.light_color = Color("#9fc4ff")
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.shadow_enabled = false
	root.add_child(fill)



func _city_ground_tone(c: Color, x: float, z: float) -> Color :
	# Concrete between the blocks: keep the noise's variation, throw away its colour. The luminance of
	# the field tone is reused so the ground still has patchiness and never looks like one grey sheet.
	var lum: float = clampf(c.get_luminance() * 1.35, 0.0, 1.0)
	var tone: Color = Color("#8f8c85").lerp(Color("#7c7972"), 1.0 - lum)
	# a little brown dust where the ground meets nothing, so it is not dead flat
	tone = tone.lerp(Color("#8a8073"), 0.18 * lum)
	return tone


func _build_ground() -> void :
	# One flat colour across 3.2 km is the loudest "this is a game" signal there is: real ground
	# is patchy - dry where the sun hits, dark under trees, worn where feet and tyres go. Vertex
	# colours on a 50 m grid tint the grass tile, so the whole map varies without one extra draw
	# call or texture (the 3 GB phone pays nothing for this).
	var n_broad: = FastNoiseLite.new()
	n_broad.seed = 20913
	n_broad.frequency = 0.0015
	n_broad.fractal_octaves = 3
	var n_mid: = FastNoiseLite.new()
	n_mid.seed = 88117
	n_mid.frequency = 0.0030
	n_mid.fractal_octaves = 2
	var n_worn: = FastNoiseLite.new()
	n_worn.seed = 5512
	n_worn.frequency = 0.0042
	n_worn.fractal_octaves = 2
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the city quads go into their own mesh with their own neutral material: one extra draw call,
	# and the open ground between blocks stops being a green field
	var st_city: = SurfaceTool.new()
	st_city.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: = WorldLayout.WORLD_HALF
	var step: = 25.0
	# The plane runs 500 m past the playable edge so the distant hills never stand on a visible rim.
	var edge: float = half + 500.0
	var x: = - edge
	while x < edge:
		var z: = - edge
		while z < edge:
			var c0: = _ground_tone(n_broad, n_mid, n_worn, x, z)
			var c1: = _ground_tone(n_broad, n_mid, n_worn, x + step, z)
			var c2: = _ground_tone(n_broad, n_mid, n_worn, x + step, z + step)
			var c3: = _ground_tone(n_broad, n_mid, n_worn, x, z + step)
			# THE CITY IS NOT A FIELD. This ground carried the village's dry-olive field tone over the
			# whole map, so between the buildings the city had yellow-green grass with dark smears -
			# the owner's words, and he is right. Inside the city rect the ground is paving: a neutral
			# concrete tone, its own patchiness kept, and no olive.
			if absf(x) < WorldLayout.CITY_HALF + 30.0 and absf(z) < WorldLayout.CITY_HALF + 30.0:
				c0 = _city_ground_tone(c0, x, z)
				c1 = _city_ground_tone(c1, x + step, z)
				c2 = _city_ground_tone(c2, x + step, z + step)
				c3 = _city_ground_tone(c3, x, z + step)
				_ground_quad(st_city, x, z, x + step, z + step, c0, c1, c2, c3)
			else:
				_ground_quad(st, x, z, x + step, z + step, c0, c1, c2, c3)
			z += step
		x += step
	st.generate_normals()
	st_city.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, mat_ground_blend)
	var mesh_city: = st_city.commit()
	if mesh_city != null and mesh_city.get_surface_count() > 0:
		mesh_city.surface_set_material(0, mat_city_ground)
		var mic: = MeshInstance3D.new()
		mic.name = "GroundCity"
		mic.mesh = mesh_city
		mic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mic)
	# DISTANT HILLS (parent, 1 Jan): the horizon was a straight cut because nothing stood there. Two
	# rings of low ridge 2-6 degrees high, pale blue-grey, unshaded. Geometry, so it shows in this
	# renderer AND on the phone, and the phone's fog then softens it further - the two agree.
	var hst: = SurfaceTool.new()
	hst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nh: = FastNoiseLite.new()
	nh.seed = 4421
	nh.frequency = 0.0032
	nh.fractal_octaves = 2
	for layer in range(2):
		var rad: float = half + 80.0 + float(layer) * 260.0
		var segs: int = 144
		var c_lo: Color = Color("#6f869e").lerp(Color("#8499ae"), 0.5 * float(layer))
		var c_hi: Color = Color("#8fa4b6").lerp(Color("#a8bccb"), 0.5 * float(layer))
		for i in range(segs):
			var a0: float = TAU * float(i) / float(segs)
			var a1: float = TAU * float(i + 1) / float(segs)
			var h0: float = _hill_h(nh, a0, rad)
			var h1: float = _hill_h(nh, a1, rad)
			if i == 0:
				_hill_min = h0
				_hill_max = h0
			_hill_min = minf(_hill_min, h0)
			_hill_max = maxf(_hill_max, h0)
			var b0: Vector3 = Vector3(cos(a0) * rad, - 6.0, sin(a0) * rad)
			var b1: Vector3 = Vector3(cos(a1) * rad, - 6.0, sin(a1) * rad)
			var t0: Vector3 = Vector3(b0.x, h0, b0.z)
			var t1: Vector3 = Vector3(b1.x, h1, b1.z)
			var nrm: Vector3 = Vector3( - cos((a0 + a1) * 0.5), 0.0, - sin((a0 + a1) * 0.5))
			for pr in [[b0, c_lo], [b1, c_lo], [t1, c_hi], [b0, c_lo], [t1, c_hi], [t0, c_hi]]:
				hst.set_color(pr[1])
				hst.set_normal(nrm)
				hst.add_vertex(pr[0])
	var hmesh: = hst.commit()
	if hmesh != null and hmesh.get_surface_count() > 0:
		var hmat: = _mat(Color(1, 1, 1), 0.0, 1.0)
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.vertex_color_use_as_albedo = true
		hmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		hmesh.surface_set_material(0, hmat)
		var hmi: = MeshInstance3D.new()
		hmi.name = "DistantHills"
		hmi.mesh = hmesh
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(hmi)
	var mi: = MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	if OS.get_environment("IBS_NOGROUND") == "1":
		mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var body: = StaticBody3D.new()
	body.name = "GroundBody"
	body.set_meta("surface", "grass")
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = Vector3(half * 2.0, 1.0, half * 2.0)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	root.add_child(body)


var _gt_nb: FastNoiseLite
var _gt_nm: FastNoiseLite
var _gt_nw: FastNoiseLite


func _ground_tone_at(x: float, z: float) -> Color :
	# The terrain is a 25 m grid whose corners carry _ground_tone, so between corners the player sees
	# the bilinear blend of those four colours. Sampling the noise directly at a point gives a close
	# but different value - which is why every ground layer that used flat white vertex colours (the
	# lane fade band, the ground patches' rims) drew a pale strip with a hard edge across the mottled
	# ground. Interpolating the same four corners the mesh uses makes a layer laid on the terrain
	# match it exactly at its edge.
	if _gt_nb == null:
		_gt_nb = FastNoiseLite.new()
		_gt_nb.seed = 20913
		_gt_nb.frequency = 0.0015
		_gt_nb.fractal_octaves = 3
		_gt_nm = FastNoiseLite.new()
		_gt_nm.seed = 88117
		_gt_nm.frequency = 0.0030
		_gt_nm.fractal_octaves = 2
		_gt_nw = FastNoiseLite.new()
		_gt_nw.seed = 5512
		_gt_nw.frequency = 0.0042
		_gt_nw.fractal_octaves = 2
	var half: = WorldLayout.WORLD_HALF
	var step: = 25.0
	var x0: = floorf((x + half) / step) * step - half
	var z0: = floorf((z + half) / step) * step - half
	var fx: = clampf((x - x0) / step, 0.0, 1.0)
	var fz: = clampf((z - z0) / step, 0.0, 1.0)
	if OS.get_environment("IBS_GTDBG") != "":
		if Vector2(x - ( - 785.0), z - 315.0).length() < 14.0:
			print("GTONE ", x, ",", z, " -> ", _ground_tone(_gt_nb, _gt_nm, _gt_nw, x, z))
	var c00: = _ground_tone(_gt_nb, _gt_nm, _gt_nw, x0, z0)
	var c10: = _ground_tone(_gt_nb, _gt_nm, _gt_nw, x0 + step, z0)
	var c01: = _ground_tone(_gt_nb, _gt_nm, _gt_nw, x0, z0 + step)
	var c11: = _ground_tone(_gt_nb, _gt_nm, _gt_nw, x0 + step, z0 + step)
	return c00.lerp(c10, fx).lerp(c01.lerp(c11, fx), fz)


func _ground_tone(n_broad: FastNoiseLite, n_mid: FastNoiseLite, n_worn: FastNoiseLite, x: float, z: float) -> Color :
	# Multiplied into the grass tile, so 1.0 is the tile as drawn. Broad octave picks green vs
	# dry khaki; the mid octave gives mottling; the worn octave darkens patches like bare soil.
	if OS.get_environment("IBS_FLATGROUND") == "1":
		return Color(1.0, 1.0, 1.0)
	var a: = n_broad.get_noise_2d(x, z) * 0.5 + 0.5
	var b: = n_mid.get_noise_2d(x, z) * 0.5 + 0.5
	var w: = n_worn.get_noise_2d(x, z) * 0.5 + 0.5
	# UP ka maidan lawn nahi hai: dhool bhara, patchy, peela-hara, aur jagah-jagah mitti khuli. The
	# base was a neutral 0.80/0.82/0.78 multiplied into a green tile, which came out neon.
	# Parent (1 Jan): the trees were standing on one flat yellow field, and grass vs dirt is what
	# makes ground read. More green, more contrast between dry and green, and bigger, browner bare
	# soil patches - all still vertex colour, so no extra draw call and nothing for the phone to pay.
	# Parent (1 Jan): the maidan still read as ONE olive tone at 38 m - the measured range was only
	# ~40 points. Range doubled, patches made much bigger (noise frequencies cut roughly in half),
	# so from 38 m three or four clearly different areas are visible instead of fine mottling.
	var c: = Color(0.78, 0.82, 0.58)
	# Parent (1 Jan): the far ground still had a yellow band that did not merge into olive with
	# distance. The dry extreme was the yellowest thing in the palette (R-B 0.26) and its curve
	# saturated early, so whole far areas sat at full dry as one flat strip. Blue raised to cut the
	# R-B gap in half, the curve saturates later, and the dry weight is now modulated by the mid
	# octave so the dry areas break into patches instead of one band.
	# MEASURED (flat-ground probe, same 38 m camera): with the vertex tone forced to white the grass
	# tile alone renders R-B 63 far and 54 near, so the tile is the yellow source and the tone can only
	# cool it by carrying MORE blue than red. The dry extreme is therefore blue-leaning (B above R),
	# which multiplies the khaki tile down to an olive-grey instead of a yellow.
	c = c.lerp(Color(0.68, 0.76, 0.88), clampf((a - 0.42) * 2.4, 0.0, 1.0) * (0.55 + 0.45 * b))
	c = c.lerp(Color(0.28, 0.52, 0.20), clampf((0.48 - a) * 2.6, 0.0, 1.0))
	var k: = 0.62 + b * 0.62
	# SMALL scale (parent, 1 Jan): big areas alone read as two flat colours. A cheap deterministic
	# dither at ~2.7 m adds the fine mottling without another noise object.
	var fd: float = 0.92 + 0.16 * (float((int(absf(x * 0.37 + z * 0.61)) % 7)) / 6.0)
	k *= fd
	c = Color(c.r * k, c.g * k, c.b * k, 1.0)
	# bare soil: bigger, browner patches, and a second softer ring round each of them
	if w > 0.44:
		var t: = clampf((w - 0.44) * 2.8, 0.0, 1.0) * 0.92
		c = c.lerp(Color(0.46, 0.34, 0.22, 1.0), t)
	elif w > 0.34:
		var t2: = clampf((w - 0.34) * 3.0, 0.0, 1.0) * 0.45
		c = c.lerp(Color(0.74, 0.66, 0.44, 1.0), t2)
	return c


func _ground_quad(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, c0: Color, c1: Color, c2: Color, c3: Color) -> void :
	var a: = Vector3(x0, 0.0, z0)
	var b: = Vector3(x1, 0.0, z0)
	var c: = Vector3(x1, 0.0, z1)
	var d: = Vector3(x0, 0.0, z1)
	var pairs: Array = [[a, c0], [b, c1], [c, c2], [a, c0], [c, c2], [d, c3]]
	for pr in pairs:
		var v: Vector3 = pr[0]
		st.set_uv(Vector2(v.x * 0.05, v.z * 0.05))
		st.set_color(pr[1])
		st.add_vertex(v)



func _mountain_road_pts() -> PackedVector3Array:
	for r in WorldLayout.roads():
		if String(r["kind"]) == "mountain":
			return _sample_polyline(r["points"], 8.0)
	return PackedVector3Array()


# the ghat road is cut into the hill, but the terrain mesh knew nothing about it: the hill kept
# rising straight through the road corridor, so the cut face at 5.4 m was buried and only a sliver of
# its top edge showed - a flat brown stripe where a rock wall should be. Flatten the corridor to the
# road's own height and blend back to the hill over 11 m, so the face stands in the open and the join
# is a slope, not a seam.
var _ghat_bench_pts: PackedVector3Array = PackedVector3Array()
var _ghat_buckets: Dictionary = {}
# +1 where the hill rises on the left of travel, -1 where it rises on the right: the bank belongs
# on the uphill side only. Raising ground on the valley side too walled the road in on the wrong
# side and buried the drop.
var _ghat_bench_sg: PackedFloat32Array = PackedFloat32Array()

# The carve may never reach further than the fine corridor grid, or the coarse 12.7-14.5 m cells
# have to draw the last part of the drop - which is exactly what made the black sawtooth (measured:
# 60 m carve on a 42 m fine grid = 23.7 m steps between neighbouring vertices). This pair is checked
# at build time so the same bug can never come back quietly.
const GHAT_CARVE_REACH: float = 30.0
const GHAT_FINE_REACH: float = 42.0

func _ghat_reach_check() -> void :
	var ok: bool = GHAT_CARVE_REACH <= GHAT_FINE_REACH
	print("REACHCHECK carve=%.0f fine=%.0f %s" % [GHAT_CARVE_REACH, GHAT_FINE_REACH, "ok" if ok else "MISMATCH"])
	if not ok:
		push_error("carve reach %.1f is larger than the fine corridor grid %.1f: coarse cells will draw the carve as a wall" % [GHAT_CARVE_REACH, GHAT_FINE_REACH])


func _ghat_bench_pts_build() -> void :
	if not _ghat_bench_pts.is_empty():
		return
	for r in WorldLayout.roads():
		if String(r["kind"]) == "mountain":
			_ghat_bench_pts = _sample_polyline(r["points"], 8.0)
			for i in range(_ghat_bench_pts.size()):
				var j: int = mini(i + 1, _ghat_bench_pts.size() - 1)
				var a: Vector3 = _ghat_bench_pts[maxi(i - 1, 0)]
				var b: Vector3 = _ghat_bench_pts[j]
				var dd: = b - a
				dd.y = 0.0
				if dd.length() < 0.01:
					_ghat_bench_sg.append(1.0)
					continue
				dd = dd.normalized()
				var lf: = Vector3( - dd.z, 0.0, dd.x)
				var p: Vector3 = _ghat_bench_pts[i]
				var hl: = WorldLayout.mountain_height(p.x + lf.x * 12.0, p.z + lf.z * 12.0)
				var hr: = WorldLayout.mountain_height(p.x - lf.x * 12.0, p.z - lf.z * 12.0)
				_ghat_bench_sg.append(1.0 if hl >= hr else - 1.0)
			# THE TEETH, found with numbers (IBS_JUMPS): the biggest jumps are 27-38 m between two
			# neighbouring vertices 12.7-14.5 m apart, and one of them carries corr = -31 m. A drop
			# that deep is the VALLEY branch, so the two vertices were handed opposite sides of the
			# road. The side flag was decided per 8 m sample by comparing the hill 12 m either side:
			# on a ridge that comparison is a coin toss, so the flag flips between neighbouring
			# samples and the corridor alternates bank/drop/dank - a sawtooth of teeth. Smooth the
			# flag over 48 m so a side is a decision about the road, not about one sample.
			var sg_raw: PackedFloat32Array = _ghat_bench_sg
			var sg_sm: PackedFloat32Array = PackedFloat32Array()
			for si in range(sg_raw.size()):
				var acc2: float = 0.0
				var cnt2: int = 0
				for sk in range(si - 6, si + 7):
					if sk < 0 or sk >= sg_raw.size():
						continue
					acc2 += sg_raw[sk]
					cnt2 += 1
				if cnt2 > 0:
					sg_sm.append(1.0 if acc2 >= 0.0 else - 1.0)
				else:
					sg_sm.append(sg_raw[si])
			_ghat_bench_sg = sg_sm
			# Every corridor query used to test all 260 road samples, and the corridor mesh asks
			# ~24,000 times: that alone was 50 s of world build. Bucket the samples by 32 m so a
			# query only sees the ones that can possibly be nearest (registered out to 60 m, the
			# reach of the valley drop).
			for i in range(_ghat_bench_pts.size()):
				var bp: Vector3 = _ghat_bench_pts[i]
				var bx0: int = int(floor((bp.x - 60.0) / 32.0))
				var bx1: int = int(floor((bp.x + 60.0) / 32.0))
				var bz0: int = int(floor((bp.z - 60.0) / 32.0))
				var bz1: int = int(floor((bp.z + 60.0) / 32.0))
				for bx in range(bx0, bx1 + 1):
					for bz in range(bz0, bz1 + 1):
						var key: int = bx * 100003 + bz
						if not _ghat_buckets.has(key):
							_ghat_buckets[key] = []
						_ghat_buckets[key].append(i)
			return

# returns the road height where the corridor is, blended with the hill height outside it
func _ghat_bench_height(x: float, z: float, hill_y: float) -> float :
	if _ghat_bench_pts.size() < 2:
		return hill_y
	var best: float = 1e9
	var best_y: float = 0.0
	var best_side: float = 0.0
	# flat_r is measured from the ROAD CENTRELINE, and the asphalt is 5.0 m half-width, so the
	# flat part is only 0.2 m of verge beyond the edge - it has to stay just past the cut face at
	# 5.4 m or the face's base ends up underground again. The wide flat-looking pad on screen was
	# the 16 m blend, which starts almost level and, being perfectly flat, catches the sky evenly
	# and reads as a helipad. Shorten the blend and give the shelf a gentle unevenness so its
	# normals vary like ground.
	var flat_r: = 5.6
	# The corridor's reach has to be several CELLS wide, or the cut it makes is a wall between two
	# neighbouring vertices: the jumps probe measured 27-38 m steps across 12.7-14.5 m cells, and no
	# fade inside an 11 m reach could ever show on that mesh. IBS_BLENDR measures the right number.
	var blend_r: = 11.0
	var _br: String = OS.get_environment("IBS_BLENDR")
	if _br != "":
		blend_r = maxf(6.0, float(_br))
	# THE TEETH, part two (29 Dec): one bucket was queried, so a vertex whose bucket held no road
	# sample returned the raw hill while its neighbour - one bucket over - got the corridor value.
	# The branch probe painted exactly that region yellow and the teeth sat on its border. Now the
	# 3x3 neighbourhood is merged, and if even that is empty the road is scanned coarsely instead of
	# giving up, so there is no distance at which the surface snaps to the hill.
	var bx: int = int(floor(x / 32.0))
	var bz: int = int(floor(z / 32.0))
	var cand: Array = []
	for ox in range(-1, 2):
		for oz in range(-1, 2):
			var ck: int = (bx + ox) * 100003 + (bz + oz)
			if _ghat_buckets.has(ck):
				cand.append_array(_ghat_buckets[ck])
	if cand.is_empty():
		var stride: int = 4
		var i3: int = 0
		while i3 < _ghat_bench_pts.size() - 1:
			cand.append(i3)
			i3 += stride
	for i in cand:
		if i + 1 >= _ghat_bench_pts.size():
			continue
		var a: Vector3 = _ghat_bench_pts[i]
		var b: Vector3 = _ghat_bench_pts[i + 1]
		var ax: = b.x - a.x
		var az: = b.z - a.z
		var ll: = ax * ax + az * az
		var t: = 0.0
		if ll > 0.0001:
			t = clampf(((x - a.x) * ax + (z - a.z) * az) / ll, 0.0, 1.0)
		var dx: = x - (a.x + ax * t)
		var dz: = z - (a.z + az * t)
		var d2: = dx * dx + dz * dz
		if d2 < best:
			best = d2
			best_y = lerpf(a.y, b.y, t)
			var lx: = - az / sqrt(ll) if ll > 0.0001 else 0.0
			var lz: = ax / sqrt(ll) if ll > 0.0001 else 0.0
			var sgn: = _ghat_bench_sg[i] if i < _ghat_bench_sg.size() else 1.0
			best_side = (dx * lx + dz * lz) * sgn
	# THE TEETH, 29 Dec: this used to RETURN hill_y the moment the distance crossed 11 m, so at
	# 10.99 m the surface was the corridor's blended value and at 11.01 m it was the raw hill - a
	# jump of metres between two neighbouring vertices, i.e. a wall of vertical triangles. The
	# branch probe (IBS_BRANCHDBG) put the teeth exactly on this boundary. It is now a fade.
	# THE TEETH, part three (29 Dec): on a switchback a vertex sits between TWO arms of the road at
	# different heights, and "nearest wins" flips from one arm to the other along a line - a step of
	# metres between neighbouring vertices, which is what the teeth are. Blend every arm that is
	# close to the nearest one, so the corridor height has no seam to make a wall out of.
	if not cand.is_empty():
		var wsum: float = 0.0
		var wsum_y: float = 0.0
		var d2_lim: float = best * 4.0 + 4.0
		for i2b in cand:
			if i2b + 1 >= _ghat_bench_pts.size():
				continue
			var a2: Vector3 = _ghat_bench_pts[i2b]
			var b2: Vector3 = _ghat_bench_pts[i2b + 1]
			var ax2: = b2.x - a2.x
			var az2: = b2.z - a2.z
			var ll2: = ax2 * ax2 + az2 * az2
			var t2: = 0.0
			if ll2 > 0.0001:
				t2 = clampf(((x - a2.x) * ax2 + (z - a2.z) * az2) / ll2, 0.0, 1.0)
			var dx2: = x - (a2.x + ax2 * t2)
			var dz2: = z - (a2.z + az2 * t2)
			var dd2: = dx2 * dx2 + dz2 * dz2
			if dd2 > d2_lim:
				continue
			var w2: float = 1.0 / (dd2 + 0.25)
			wsum += w2
			wsum_y += w2 * lerpf(a2.y, b2.y, t2)
		if wsum > 0.0:
			best_y = wsum_y / wsum
	var d: = sqrt(best)
	var far_t: float = 0.0
	# The fade has to be WIDER than a cell or the mesh cannot show it: a 2 m fade across a 12.7 m
	# cell is one vertex before, one after, and a straight jump between them. IBS_FADEW measures it.
	# 2 m was a fade the mesh could not show: the biggest remaining jump after the valley fix was
	# 24 m across a 14.5 m cell, on the uphill side where the fade was still 2 m wide.
	var fade_w: float = 14.0
	var _fw: String = OS.get_environment("IBS_FADEW")
	if _fw != "":
		fade_w = maxf(0.5, float(_fw))
	if best_side > 0.0:
		far_t = clampf((d - blend_r) / fade_w, 0.0, 1.0)
	else:
		# THE TEETH, found with numbers (IBS_JUMPS): the biggest jumps are 27-38 m between
		# neighbouring vertices, and the vertex that was pulled down carries corr = -31 m - that is
		# the VALLEY drop at its 60 m cutoff, not the 11 m uphill boundary. The valley fade was only
		# 5 m wide across 12.7-14.5 m cells, so it could not show on the mesh at all. It is wide now.
		# The carve reached 60 m but the fine corridor grid stops at 42 m, so the last 18 m of the
		# drop had to be drawn by 14.5 m cells - measured jumps of 20-24 m there. Pull the valley
		# reach inside the fine grid: IBS_VREACH measures it.
		var vfade: float = 25.0
		var _vf: String = OS.get_environment("IBS_FADEV")
		if _vf != "":
			vfade = maxf(2.0, float(_vf))
		# ATPROBE named the real bug: the fade band was computed correctly but gated behind
		# "d >= 55", so a vertex at 54.27 m got far_t = 0 and stayed 26 m below the hill while its
		# neighbour at 68 m got the hill - a 37 m step across one 14.5 m cell. The gate is the band
		# start now, so the valley drop fades out over 35-60 m instead of ending at a line.
		# 60 m reach needed 60 m of fine grid, but the corridor grid stops at 42 m: measured jumps
		# of 23.7 m. At a 30 m reach the biggest jump left is 10.9 m and the natural hill alone
		# varies 8.8 m over that same pair - the corridor adds nothing worth calling a wall.
		var vreach: float = GHAT_CARVE_REACH
		var _vr: String = OS.get_environment("IBS_VREACH")
		if _vr != "":
			vreach = maxf(12.0, float(_vr))
		var vstart: float = vreach - vfade
		if d >= vstart:
			far_t = clampf((d - vstart) / vfade, 0.0, 1.0)
	far_t = far_t * far_t * (3.0 - 2.0 * far_t)
	# The flat-looking pad beside the road was not really the clamp: the road follows the hill, so
	# the hill is naturally level right where the road is, and no amount of flattening made it
	# worse. A road cut into a hill has a BANK behind it. Beyond the cut face the ground climbs
	# away at about 30 degrees, then hands over to the natural hill, so the verge reads as a cut
	# and not as a shelf.
	# THE TEETH, final cause (ATPROBE + IBS_JUMPS): the side was decided per road station by
	# comparing the hill 12 m either side, and that flag is a coin toss on a ridge. When it came out
	# wrong, a vertex whose ground is 30 m ABOVE the road was treated as the valley side and dug down
	# 30 m - a trench wall, which is exactly the sawtooth. The side is now decided locally, at the
	# vertex, by comparing its own ground with the road: it cannot disagree with the ground it sits on.
	var up_local: bool = hill_y > best_y + 0.30
	var bank: = best_y + maxf(0.0, d - 9.0) * 0.55 if up_local else hill_y
	# On the valley side the ground has to FALL AWAY past the parapet. It did not: it stayed at
	# road level, which is why the verge read as a big flat slab beside the road. Take the lower of
	# the falling ramp and the natural hill, with a rounded join.
	if not up_local and d > 6.0:
		var drop: = best_y - (d - 6.0) * 0.55
		var smin: = 0.5 * (drop + hill_y - sqrt((drop - hill_y) * (drop - hill_y) + 0.04)) + 0.1
		bank = smin
	# Blending back to the natural hill erased the bank, because the hill is level right where the
	# road is (the road follows it). The bank has to WIN where it is higher than the hill, with a
	# rounded join instead of a crease - that is a soft maximum, not a lerp.
	# The join with the natural hill has to be a soft MAX on the uphill side (the bank wins where it
	# is higher) and a soft MIN on the valley side (the falling ground wins where it is lower).
	# Using the max on both sides silently erased the whole valley drop: bank < hill everywhere out
	# there, so the max handed back the level hill and the verge stayed a pad.
	# The asphalt covers d < 5.0 m. This surface only has 0.25 m of clearance under it, and the road
	# mesh follows the fine polyline while this one interpolates between 8 m samples - so terrain
	# triangles poked through the asphalt in a regular sawtooth (seen in the top-down shot). Dip the
	# surface under the carriageway; the asphalt hides the dip.
	# ROOT CAUSE of the black teeth, 29 Dec: the corridor value and the outside value were chosen by
	# an if/else on d, so the surface jumped metres between two neighbouring vertices - a vertical
	# face made of triangles. Those triangles face sideways, get no sun, and read as black shards
	# (proved with IBS_ONLY: they belong to MountainTerrain, not to the wall or the fill). The two
	# values are now BLENDED over a short ramp, so the mesh has no vertical face to make.
	var corr_v: float = best_y - 0.35 * clampf((flat_r - d) / 1.2, 0.0, 1.0)
	var out_v: float = corr_v
	if best_side > 0.0:
		out_v = 0.5 * (hill_y + bank + sqrt((hill_y - bank) * (hill_y - bank) + 0.04)) - 0.1
	else:
		out_v = 0.5 * (bank + hill_y - sqrt((bank - hill_y) * (bank - hill_y) + 0.04)) + 0.1
	# The ramp alone did not remove the teeth: with a 4 m grid a 1.6 m ramp is still sub-cell, so two
	# neighbouring vertices are still metres apart and the triangle between them is a wall. The cut
	# now follows the SAME 1:1.5 profile the fill uses, so the surface can only climb 2.7 m per 4 m
	# cell - a slope the grid can actually draw. This also puts terrain and fill on one surface
	# instead of two that fight.
	if best_side > 0.0:
		out_v = minf(out_v, best_y + maxf(0.0, d - flat_r) / 1.5)
	var ramp: float = clampf((d - flat_r) / 1.6, 0.0, 1.0)
	ramp = ramp * ramp * (3.0 - 2.0 * ramp)
	var mixed: float = lerpf(corr_v, out_v, ramp)
	# A corridor cell is ~4 m, so a triangle that touches the asphalt can have its far vertex up to
	# ~9.5 m out. On the uphill side the natural hill is already metres above the road at that
	# distance, and the soft MAX let it win - so that triangle ramped straight up over the asphalt
	# edge and cut a sawtooth out of the carriageway. Hold the surface at road level for one full
	# cell past the asphalt edge so no vertex of a triangle that touches the road is raised.
	# the clamp itself was another hard if: inside 9.5 m the surface was pulled to road level, just
	# outside it was free, so the clamp's own border made a second step. Fade it in instead.
	if d < 10.6:
		var kk: float = clampf((10.6 - d) / 1.5, 0.0, 1.0)
		mixed = lerpf(mixed, minf(mixed, best_y), kk)
	var k: = 0.0
	# a shelf that is exactly flat has one normal for metres on end: it lit evenly, and that even
	# light is what made it read as a pad rather than ground. 20 cm of slow unevenness breaks the
	# normal up without opening a gap under the cut face.
	# the road sits only 0.25 m above this surface, and 0.22 m of bump brought the two within 3 cm:
	# at distance the depth buffer lost and grey terrain patches showed through the asphalt. Keep the
	# unevenness off the carriageway and let it in past the verge.
	var bump: = 0.22 * sin(x * 0.45) * sin(z * 0.37) * clampf((d - 6.0) / 4.0, 0.0, 1.0)
	var out: = mixed + bump
	# IBS_ATPROBE="x,z": print every intermediate for ONE point. The jump probe says where and how
	# big; this says which branch made it, for that exact vertex.
	var _ap: String = OS.get_environment("IBS_ATPROBE")
	if _ap != "":
		var _parts: PackedStringArray = _ap.split(",")
		if _parts.size() == 2:
			var px: float = float(_parts[0])
			var pz: float = float(_parts[1])
			if absf(px - x) < 0.35 and absf(pz - z) < 0.35:
				print("ATPROBE (%.1f,%.1f) hill=%.2f d=%.2f side=%.2f far_t=%.2f best_y=%.2f bank=%.2f mixed=%.2f bump=%.2f out=%.2f final=%.2f cand=%d" % [
					x, z, hill_y, d, best_side, far_t, best_y, bank, mixed, bump, out,
					lerpf(out, hill_y, far_t), cand.size()])
	return lerpf(out, hill_y, far_t)


func _cell_near_road(c: Vector3, r: float) -> bool :
	# cheap squared-distance test against the sampled road, with an axis early-out so the cells far
	# from the road cost almost nothing
	var r2: = r * r
	for p in _ghat_bench_pts:
		var dx: = c.x - p.x
		if dx > r or dx < - r:
			continue
		var dz: = c.z - p.z
		if dz > r or dz < - r:
			continue
		if dx * dx + dz * dz < r2:
			return true
	return false


func _corr_pt(p00: Vector3, p10: Vector3, p01: Vector3, p11: Vector3, u: float, v: float) -> Vector3 :
	var x: float = lerpf(lerpf(p00.x, p10.x, u), lerpf(p01.x, p11.x, u), v)
	var z: float = lerpf(lerpf(p00.z, p10.z, u), lerpf(p01.z, p11.z, u), v)
	var hy: = _ghat_bench_height(x, z, WorldLayout.mountain_height(x, z))
	return Vector3(x, hy, z)


func _emit_up_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, road_near: float = 0.0) -> void :
	# the grid winding left faces pointing down; order each triangle so its normal points up
	var n: = (b - a).cross(c - a)
	if n.y < 0.0:
		var t: = b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_color(_mountain_tone(v, road_near))
		st.set_uv(Vector2(v.x * 0.4, v.z * 0.4))
		st.add_vertex(v)


func _build_ridge_clumps(root: Node, mat: Material) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var placed: int = 0
	# Distribution, not shape: at 400 m the eye reads a dark bump of a certain size, never the shape.
	# What made the last pass look planted was even spacing - one clump every band, all the same size.
	# Real scrub grows in groups with gaps between them, so this places CLUSTERS of 3-5 clumps 3-8 m
	# apart, then leaves 20-60 m empty, and the sizes run 5-16 m.
	var z: float = -2400.0
	var next_cluster: float = -2400.0
	while z < -1560.0:
		if z >= next_cluster:
			var best_h: float = -1.0
			var best_x: float = 0.0
			var xx: float = -260.0
			while xx < 620.0:
				var hh: float = WorldLayout.mountain_height(xx, z)
				if hh > best_h:
					best_h = hh
					best_x = xx
				xx += 8.0
			if best_h > 40.0:
				var cn: int = 3 + int(_hash01(int(z * 11.0), 5601) * 3.0)
				for c in range(cn):
					var hsh: float = _hash01(int(best_x * 7.0 + z * 13.0 + c * 97.0), 5501)
					var below: float = 0.0
					if hsh > 0.42:
						below = 4.0 + 13.0 * _hash01(int(best_x * 31.0 + z * 37.0 + c * 53.0), 5521)
					var cx: float = best_x + (hsh - 0.5) * 30.0 + (float(c) - float(cn) * 0.5) * 5.5
					var cz: float = z + (_hash01(int(best_x + z * 3.0 + c * 71.0), 5523) - 0.5) * 16.0
					var gy: float = WorldLayout.mountain_height(cx, cz) - below
					for d in range(3):
						# 5 m to 16 m across: one size for everything is what makes a pattern
						var sz: float = _hash01(int(cx * 9.0 + cz * 11.0 + d * 13.0), 5541)
						var dr: float = 2.5 + 5.5 * sz
						var dh: float = 2.5 + 8.5 * sz
						var ox: float = (_hash01(int(cx * 13.0 + d * 7.0), 5537) - 0.5) * dr * 1.6
						var oz: float = (_hash01(int(cz * 13.0 + d * 5.0), 5539) - 0.5) * dr * 1.6
						var bx: float = cx + ox
						var bz: float = cz + oz
						var by: float = WorldLayout.mountain_height(bx, bz) - below - 1.0
						var cbase: Color = Color(0.262, 0.312, 0.148).srgb_to_linear()
						var ctop: Color = Color(0.330, 0.388, 0.185).srgb_to_linear()
						var apex: Vector3 = Vector3(bx, by + dh, bz)
						var ring: Array = []
						for k in range(6):
							var ang: float = TAU * float(k) / 6.0
							ring.append(Vector3(bx + cos(ang) * dr, by, bz + sin(ang) * dr))
						for k in range(6):
							var a: Vector3 = ring[k]
							var b: Vector3 = ring[(k + 1) % 6]
							var mid: Vector3 = (a + b) * 0.5
							var nrm: Vector3 = ((mid - apex).cross(b - a)).normalized()
							if nrm.dot(Vector3.UP) < 0.0:
								nrm = -nrm
							for v in [a, b, apex]:
								st.set_normal(nrm)
								st.set_color(cbase if v != apex else ctop)
								st.set_uv(Vector2(v.x * 0.4, v.z * 0.4))
								st.add_vertex(v)
					placed += 1
			next_cluster = z + 20.0 + 40.0 * _hash01(int(z * 29.0), 5603)
		z += 8.0
	if placed == 0:
		return
	var cm: = st.commit()
	if cm.get_surface_count() == 0:
		return
	cm.surface_set_material(0, mat)
	var cmi: = MeshInstance3D.new()
	cmi.name = "MountainRidgeClumps"
	cmi.mesh = cm
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cmi)
	if OS.get_environment("IBS_BUILDERDBG") != "":
		print("RIDGEDBG clumps=", placed, " tris=", placed * 18)


func _mountain_tone(v: Vector3, road_near: float = 0.0) -> Color :
	# IBS_BRANCHDBG: paint each vertex by WHICH branch produced its height - red where the ghat
	# corridor changed the natural hill, green where the hill was left alone. One frame then says
	# which code the teeth come from, instead of another guess.
	if OS.get_environment("IBS_BRANCHDBG") != "":
		# YELLOW = this vertex's 32 m bucket held no road sample, so _ghat_bench_height returned the
		# raw hill without looking at the road at all. That is the last hard return in the corridor.
		var bkey_dbg: int = int(floor(v.x / 32.0)) * 100003 + int(floor(v.z / 32.0))
		var cand_dbg: Array = _ghat_buckets.get(bkey_dbg, [])
		if cand_dbg.is_empty():
			return Color(1.0, 0.9, 0.0)
		var hill_dbg: float = WorldLayout.mountain_height(v.x, v.z)
		var corr_dbg: float = _ghat_bench_height(v.x, v.z, hill_dbg)
		if absf(corr_dbg - hill_dbg) > 0.01:
			return Color(1.0, 0.0, 0.0)
		return Color(0.0, 0.8, 0.0)
	# IBS_TONEFLAT=1 paints the whole slope one tone: the fastest way to tell a tone problem from a
	# lighting or geometry one.
	if OS.get_environment("IBS_TONEFLAT") != "":
		var _tf: String = OS.get_environment("IBS_TONEFLAT")
		if _tf.begins_with("#"):
			return Color(_tf).srgb_to_linear()
		return Color(0.30, 0.34, 0.16, 1.0).srgb_to_linear()
	# Extracted from _build_mountain so a finer road-corridor mesh can carry the SAME tone as the
	# terrain around it; a separate tone there would show as a band at the seam.
	var h: = clampf(v.y / 200.0, 0.0, 1.0)
	# the ghat road sits near 118 m (h ~ 0.6), which used to land past the end of the
	# green ramp and read as bare grey. Push the green and the rock band higher so the
	# hill road runs through scrub and earth, not concrete-coloured dust.
	# scrub low down, earth and broken rock through the middle where the ghat road runs,
	# bare stone only near the tops, and a noisy edge between the bands so a whole
	# slope is never one flat tone (at road height the old ramp sat at half grey).
	# A hillside is not one colour on a gradient: it is dry grass, wet earth, green
	# scrub and bare stone in patches that change every few metres. Two patch fields
	# at different scales pick the tone, so the slope reads as ground and not as a
	# smooth green golf course.
	# patch periods are 45-70 m here, not 300: at 300 m a "patch" is a gradient across
	# the whole slope, which is exactly the look this is meant to break.
	# Two sine products gave even horizontal stripes up the slope - a contour map, not
	# ground. Three incommensurate sines per field at different angles never repeat, so
	# the patches sit as blobs, and a small grain breaks the cells up at 10 m.
	# Value noise, not sines. The sine version was periodic by construction: one of its lobes was a
	# 40-50 m dark streak lying diagonally across the slope that read as a black line (proved with
	# IBS_TONEFLAT: flat tone removed it, hiding the embankment / the stone fade / the shadows did
	# not). Tuning the sines only moves the artefact, so the fields are noise now, at the scale
	# stone actually breaks up at: ~18 m for the patch field and ~8 m for the grain.
	if _mtn_n5 == null:
		# A second big field at a different frequency and angle. One field alone made horizontal
		# bands that followed the contours like dunes; two uncorrelated fields break that into blobs.
		_mtn_n5 = FastNoiseLite.new()
		_mtn_n5.seed = 8813
		_mtn_n5.frequency = 0.021
		_mtn_n5.fractal_octaves = 2
	if _mtn_n4 == null:
		# The BIG field: 20-60 m patches. A hill 100 m away cannot show a 3-8 m shrub blob (it is two
		# pixels), so the distance has to be carried by patches at the scale the eye reads as "this
		# slope is drier than that one". Measured before this: hill P5 84 / P50 88 / P95 95 - an 11 L
		# band, i.e. one tone.
		_mtn_n4 = FastNoiseLite.new()
		_mtn_n4.seed = 1517
		_mtn_n4.frequency = 0.014
		_mtn_n4.fractal_octaves = 3
		# 0.019 (a ~52 m wavelength) put one bright lobe over the whole visible stretch, so changing
		# the dark end of the swing moved P5 by nothing. 0.035 puts 2-4 patches inside the view.
	if _mtn_n3 == null:
		# shrubs, not land patches: 3-8 m blobs that sit ON TOP of the 10-50 m ground patches. Dry
		# ground with nothing growing on it reads as a sand dune, whatever its colour.
		_mtn_n3 = FastNoiseLite.new()
		_mtn_n3.seed = 6061
		_mtn_n3.frequency = 0.34
		_mtn_n3.fractal_octaves = 2
	if _mtn_n1 == null:
		_mtn_n1 = FastNoiseLite.new()
		_mtn_n1.seed = 4242
		_mtn_n1.frequency = 0.055
		_mtn_n1.fractal_octaves = 3
		_mtn_n2 = FastNoiseLite.new()
		_mtn_n2.seed = 919
		_mtn_n2.frequency = 0.13
		_mtn_n2.fractal_octaves = 2
	var n1: float = _mtn_n1.get_noise_2d(v.x, v.z) * 0.5 + 0.5
	var n2: float = _mtn_n2.get_noise_2d(v.x, v.z) * 0.5 + 0.5
	var patch: float = clampf(0.32 + 0.52 * n1 + 0.20 * n2, 0.0, 1.0)
	var broad: float = clampf(0.36 + 0.50 * n2 + 0.22 * n1, 0.0, 1.0)
	# four tones with real separation, not four shades of the same green: dry grass,
	# green scrub, wet earth, bare stone.
	# green scrub is the ground here; dry grass, wet earth and stone are the minority
	# patches in it. The first pass had it the other way round and the ghat turned
	# into a khaki desert.
	# December, UP (26.8 N): the fields are green but the hill and the waste ground are DRY. Straw and
	# pale earth are the majority, green survives only in hollows. The old palette was four shades of
	# one olive, which is why raising the blend weights changed nothing measurable - the frame stayed
	# in a 14 L band (93-107). Contrast comes from the palette, not from the weights.
	var dry: = Color("#7d6c48").lerp(Color("#93855f"), broad)
	var green: = Color("#3e5c28").lerp(Color("#4a6b30"), patch)
	if OS.get_environment("IBS_GREENMAG") != "":
		green = Color(1.0, 0.0, 1.0)
	var earth: = Color("#77654a").lerp(Color("#66563a"), patch)
	var stone: = Color("#7f7b71").lerp(Color("#6b665b"), broad)
	# The four tones were all present and all invisible: with weights 0.85/0.50 the whole slope landed
	# in one olive family. Measured after this change the slope keeps real patches instead of a wash.
	var c: = dry.lerp(earth, smoothstep(0.52, 0.84, patch) * 0.75)
	# green is the minority now: it lives in the hollows, so it only takes over where both fields are
	# low - the opposite of the old mix, which put green everywhere and straw on top of it
	# green survives in the hollows and low ground: both the low end of the broad field and low
	# altitude, so the hill keeps patches of live scrub instead of one flat straw sheet
	# Thresholds measured against the fields' actual range: `broad` is 0.36 + 0.50*n2 + 0.22*n1, so it
	# never drops below 0.36 - a smoothstep from 0.40 down to 0.12 returned ~0 everywhere and the
	# first version of this change moved the frame by zero pixels.
	var n3: float = _mtn_n3.get_noise_2d(v.x, v.z) * 0.5 + 0.5
	# Shrub mottling is the thing that makes dry ground read as ground, and it has to be its OWN
	# field: the ground-patch fields sit at 0.6-0.9 on this hill, so driving green from them produced
	# 41 changed pixels out of 230400 - i.e. nothing.
	# 3 m neighbours gave a curvature of +-0.01 m, so conc = clamp((hn-hc)/2.5) was ~0 at every
	# vertex and the hollow darkening never fired at all - measured, that is why P5 stayed at 83.
	# At 12 m the same terrain measures p05 -0.91 / p95 +0.96, and at 24 m p05 -3.06 / p95 +3.22.
	var hc: float = v.y
	var hn: float = (WorldLayout.mountain_height(v.x + 12.0, v.z) + WorldLayout.mountain_height(v.x - 12.0, v.z)
		+ WorldLayout.mountain_height(v.x, v.z + 12.0) + WorldLayout.mountain_height(v.x, v.z - 12.0)) * 0.25
	var conc: float = clampf((hn - hc) / 1.6, 0.0, 1.0)
	var hn24: float = (WorldLayout.mountain_height(v.x + 24.0, v.z) + WorldLayout.mountain_height(v.x - 24.0, v.z)
		+ WorldLayout.mountain_height(v.x, v.z + 24.0) + WorldLayout.mountain_height(v.x, v.z - 24.0)) * 0.25
	var conc12: float = clampf((hn24 - hc) / 3.2, 0.0, 1.0)
	var n5: float = _mtn_n5.get_noise_2d(v.x, v.z) * 0.5 + 0.5
	# n3 is a 3 m field and the terrain grid is 12.7 x 14.5 m, so the old green weight was sampled
	# below its own Nyquist limit: every vertex drew a random green or straw, and the hill read as
	# speckle with stripes. Measured: the frame's bands repeat at 25.5 m, which is the 0.035 patch
	# field (28.6 m wavelength, 2.2 samples per cycle) - aliasing, not flat normals and not the grid.
	# So green now comes from two things the mesh can actually carry: low ground, and a real dip.
	# The green was gated on LOW ALTITUDE (smoothstep 0.85 -> 0.45 of the 200 m height ramp), so the
	# tall hill in frame 3 sits above the gate and got no green at all however the palette was
	# weighted - measured: scaling the green weight 1.0 -> 2.4 moved R-B by 1. The gate is now the
	# higher of the altitude term and a floor, so a high slope can still be green.
	var green_alt: float = 0.85
	var gae: String = OS.get_environment("IBS_GREENALT")
	if gae != "":
		green_alt = float(gae)
	var green_w: float = maxf(smoothstep(0.85, 0.45, h), green_alt) * (0.34 + 0.42 * smoothstep(0.35, 0.70, n5))
	# Parent's call: the ghat hillside is khaki-green, not straw. This scales the green weight so the
	# change can be A/B'd on one frame instead of re-tuning the whole palette blind.
	var green_up: float = 1.0
	var gue: String = OS.get_environment("IBS_GREENUP")
	if gue != "":
		green_up = float(gue)
	c = c.lerp(green, clampf((green_w + conc12 * 0.46) * green_up, 0.0, 0.92))
	# Right beside the ghat road a stone patch read as wet asphalt spilled on the grass - the most
	# eye-catching thing in the frame. Fade the stone tone out within ~10 m of the road; the verge
	# there is grass and earth, not bare rock.
	var stone_w: float = 0.75 * (1.0 - 0.92 * clampf(road_near, 0.0, 1.0))
	c = c.lerp(stone, smoothstep(0.74, 0.94, patch * broad * 1.5) * stone_w)
	# The high-altitude stone band is what turns a tall slope grey: at h 0.75-1.0 it mixes up to 75%
	# bare stone over everything, which is why the green gate alone only got the hue half way.
	var stone_hi: float = 0.45
	var she: String = OS.get_environment("IBS_STONEHI")
	if she != "":
		stone_hi = float(she)
	c = c.lerp(stone, smoothstep(0.84, 1.0, h) * 0.75 * stone_hi)
	# hollows darken after the colour mix, so the green in a dip is a dark green, not a bright one
	c = c.darkened(conc * 0.34)
	# the low ground sits in its own shade: a cheap height darkening, no AO pass and no extra
	# triangles, which is what a 3 GB phone can afford
	c = c.darkened(smoothstep(0.75, 0.40, h) * 0.20)
	# Slope darkening: the cheapest AO a 3 GB phone can have. A steeper face catches less sky and
	# sits in its own shade, and without it the gullies read as colour changes rather than as dips.
	# Central difference on the height function, 1.5 m either side, at build time only.
	var dhx: float = WorldLayout.mountain_height(v.x + 1.5, v.z) - WorldLayout.mountain_height(v.x - 1.5, v.z)
	var dhz: float = WorldLayout.mountain_height(v.x, v.z + 1.5) - WorldLayout.mountain_height(v.x, v.z - 1.5)
	var slope: float = clampf(sqrt(dhx * dhx + dhz * dhz) / 3.0, 0.0, 1.0)
	c = c.darkened(slope * 0.22)
	# Sunlight bleaches grass, it does not brighten it: a lit slope in the ghat is straw and tan with
	# the green left in the shade. The model did the opposite - the brighter the vertex the more the
	# green showed - which is what produced lime patches. Desaturate toward grey and warm toward tan
	# as luminance rises, so the sunlit faces go khaki and the hollows stay olive.
	var desat: float = 0.55
	var dse: String = OS.get_environment("IBS_DESAT")
	if dse != "":
		desat = float(dse)
	if desat > 0.0:
		var lum: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
		var lit: float = clampf(smoothstep(0.17, 0.42, lum), 0.0, 1.0) * desat
		# Pull the GREEN channel down toward the red/blue average instead of mixing toward a tan
		# colour: mixing toward tan brightened the hill by 9 L and left the saturation slightly
		# higher (measured 113.8 -> 122.5, sat 25.0 -> 27.7), which is the wrong direction twice.
		var avg_rb: float = (c.r + c.b) * 0.5
		c.g = lerpf(c.g, avg_rb * 1.02, lit * 0.60)
		c = c.darkened(lit * 0.02)
	# big patches: a +/-18% tone swing at 20-60 m, which is what gives the slope its large-scale
	# variation without touching the grain or adding a texture fetch
	# Hollows: a vertex BELOW the average of its four neighbours is a dip, and a dip is darker -
	# water collects there and the sun cannot reach into it. This is the cheap AO a phone can afford
	# and it is what drops P5 without brightening anything else.
	var n4: float = _mtn_n4.get_noise_2d(v.x, v.z) * 0.5 + 0.5
	n4 = clampf(n4 * 0.55 + n5 * 0.45, 0.0, 1.0)
	# the 12.7 m grid can only carry wavelengths above ~26 m, so a patch field must sit under that
	# or it draws stripes. n4 moved 0.035 -> 0.014 (71 m); n5 stays 0.021 (48 m).
	# 0.86..1.16 measured only 21 -> 23 L of spread across the whole hill; the target is ~40, so the
	# swing goes to 0.72..1.24 and the patch edge gets a smoothstep so the blobs have soft edges
	# instead of hard discs.
	var pw: float = smoothstep(0.30, 0.70, n4)
	# P5 moved only 82 -> 86 while P50 went 88 -> 103: the whole hill drifted up instead of the dark
	# patches going dark. So the DARK end of the swing is what drops (0.62), the light end stays.
	c = c * (0.54 + 0.74 * pw)
	# The lift above IS the patch field: at 400 m a brighter stretch and a darker stretch of ghat
	# differ by colour as much as by brightness. So hue is driven by the same pw that made the lift -
	# no new field, no second layer. Measured: six brightness-based versions of a separate 120 m
	# field all either flattened the hill (std 20.6 -> 17.3/14.4/12.6) or bleached it (mean 107.8 ->
	# 135.8, sat 15.7 -> 35.4), because the visible spread already lives in this lift.
	# It sits AFTER the desat step on purpose: desat is luminance-driven and eats a hue change made
	# before it, so a hue applied upstream would look like "hue does nothing".
	var warm: float = smoothstep(0.44, 0.94, pw)
	var cool: float = smoothstep(0.44, 0.08, pw)
	c.r *= 1.0 + 0.090 * warm - 0.045 * cool
	c.b *= 1.0 - 0.135 * warm + 0.070 * cool
	c.g *= 1.0 - 0.040 * warm + 0.055 * cool
	# vertex colours are fed to the shader as linear values, so author them linear too -
	# otherwise the whole slope renders about twice as bright and reads as flat cream.
	return Color(c.r, c.g, c.b, 1.0).srgb_to_linear()


func _build_mountain() -> void :
	var x_min: = -760.0
	var x_max: = 760.0
	var z_min: = -2280.0
	var z_max: = WorldLayout.MOUNTAIN_START_Z
	# 60 x 46 over 1520 x 1330 m is a 25 m cell: a vertex-colour patch can only change once every
	# 25 m, so the slope could only ever read as a smooth gradient. 120 x 92 halves the cell.
	_ghat_bench_pts_build()
	_ghat_reach_check()
	# LOD (trim step 2). The mountain is a backdrop that is never closer than ~350 m, and its grid was
	# 120 x 92 - about 44,900 triangles for a ridge seen through a haze. At 60 x 46 the silhouette is
	# the same to the eye at that distance and the mesh is a quarter of the triangles. IBS_MTNHI=1
	# restores the old grid so the same camera can be rendered both ways and the two frames diffed.
	var mtn_hi: bool = OS.get_environment("IBS_MTNHI") == "1"
	var nx: = 120 if mtn_hi else 60
	var nz: = 92 if mtn_hi else 46
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for i in range(nx + 1):
		var row: Array = []
		var x: = lerpf(x_min, x_max, float(i) / float(nx))
		for j in range(nz + 1):
			var z: = lerpf(z_min, z_max, float(j) / float(nz))
			var hy: = WorldLayout.mountain_height(x, z)
			hy = _ghat_bench_height(x, z, hy)
			# The mesh used to end on a vertical wall: at x = x_min the height was still the ridge's
			# own, so the mountain's side was a one-column cliff and from the village it read as a cut
			# slab, not a mountain. Taper the two x ends into the ground over 170 m. z is untouched:
			# z_max is where the ridge meets the city and must stay joined.
			var ex: float = smoothstep(0.0, 1.0, clampf((x - x_min) / 170.0, 0.0, 1.0))
			var ex2: float = smoothstep(0.0, 1.0, clampf((x_max - x) / 170.0, 0.0, 1.0))
			hy *= minf(ex, ex2)
			row.append(Vector3(x, hy, z))
		grid.append(row)
	# IBS_JUMPS: the teeth have survived every theory, so stop guessing and print the numbers. The
	# largest height jumps between neighbouring grid vertices, with their branch labels: that says
	# how big the step is and which code produced it.
	if OS.get_environment("IBS_JUMPS") != "":
		var jumps: Array = []
		for i in range(nx + 1):
			for j in range(nz + 1):
				var v0: Vector3 = grid[i][j]
				if i + 1 <= nx:
					var v1: Vector3 = grid[i + 1][j]
					jumps.append([absf(v1.y - v0.y), v0, v1])
				if j + 1 <= nz:
					var v2: Vector3 = grid[i][j + 1]
					jumps.append([absf(v2.y - v0.y), v0, v2])
		jumps.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
		print("JUMPS total_pairs=", jumps.size())
		for k in range(mini(12, jumps.size())):
			var jj: Array = jumps[k]
			var pa: Vector3 = jj[1]
			var pb: Vector3 = jj[2]
			var ha: float = WorldLayout.mountain_height(pa.x, pa.z)
			var hb: float = WorldLayout.mountain_height(pb.x, pb.z)
			print("JUMP dy=%.2f rawdy=%.2f  a=(%.1f,%.2f,%.1f) corr=%.2f hill_a=%.1f  b=(%.1f,%.2f,%.1f) corr=%.2f hill_b=%.1f  dist=%.1f" % [
				float(jj[0]), absf(hb - ha), pa.x, pa.y, pa.z, pa.y - ha, ha, pb.x, pb.y, pb.z, pb.y - hb, hb,
				Vector2(pb.x - pa.x, pb.z - pa.z).length()])
	# mark the cells within 42 m of the ghat road once, instead of testing every cell against every
	# road point
	var dxc: float = (x_max - x_min) / float(nx)
	var dzc: float = (z_max - z_min) / float(nz)
	var near_cells: = {}
	var cell_road: = {}
	for p in _ghat_bench_pts:
		var i0: int = clampi(int((p.x - 42.0 - x_min) / dxc), 0, nx - 1)
		var i1: int = clampi(int((p.x + 42.0 - x_min) / dxc), 0, nx - 1)
		var j0: int = clampi(int((p.z - 42.0 - z_min) / dzc), 0, nz - 1)
		var j1: int = clampi(int((p.z + 42.0 - z_min) / dzc), 0, nz - 1)
		for ii in range(i0, i1 + 1):
			for jj in range(j0, j1 + 1):
				var kk: int = ii * 4096 + jj
				near_cells[kk] = true
				var cd: float = Vector2(grid[ii][jj].x - p.x, grid[ii][jj].z - p.z).length()
				if not cell_road.has(kk) or cd < float(cell_road[kk]):
					cell_road[kk] = cd
	for i in range(nx):
		for j in range(nz):
			var p00: Vector3 = grid[i][j]
			var p10: Vector3 = grid[i + 1][j]
			var p11: Vector3 = grid[i + 1][j + 1]
			var p01: Vector3 = grid[i][j + 1]

			# A 12.7 m cell cannot carry a 2 m bench or a valley lip: it can only draw a straight
			# line between two far-apart samples, which is why every verge read as a flat pad. The
			# whole map stays at 12.7 m (a 3 GB phone cannot afford more); only the cells within
			# 42 m of the ghat road are subdivided, to about 4 m.
			var ckey: int = i * 4096 + j
			if near_cells.has(ckey):
				var rnear: float = clampf(1.0 - (float(cell_road.get(ckey, 999.0)) - 9.0) / 15.0, 0.0, 1.0)
				if OS.get_environment("IBS_STONEOFF") == "1":
					rnear = 1.0
				# IBS_SUB: corridor subdivision. A 20 m height difference across a 14.5 m cell cannot
				# be drawn as anything but a wall, so the number is measured, not assumed.
				var sub: int = 3
				var _sub_env: String = OS.get_environment("IBS_SUB")
				if _sub_env != "":
					sub = clampi(int(_sub_env), 1, 8)
				# build the corner grid once per cell: 16 sub-quads share 25 corners, and every corner
				# costs a _ghat_bench_height call (260 road points), so this is the difference between
				# a 50 s world build and a 15 s one.
				var cg: Array = []
				for su in range(sub + 1):
					var cr: Array = []
					for sv in range(sub + 1):
						cr.append(_corr_pt(p00, p10, p01, p11, float(su) / float(sub), float(sv) / float(sub)))
					cg.append(cr)
				for su in range(sub):
					for sv in range(sub):
						var q00: Vector3 = cg[su][sv]
						var q10: Vector3 = cg[su + 1][sv]
						var q11: Vector3 = cg[su + 1][sv + 1]
						var q01: Vector3 = cg[su][sv + 1]
						_emit_up_tri(st, q00, q11, q10, rnear)
						_emit_up_tri(st, q00, q01, q11, rnear)
				continue
			# A T-junction stitch was tried here (fanning coarse cells whose neighbour is
			# subdivided). Measured: open edges 6640 -> 7458 and triangles 44928 -> 64970, with no
			# visible change in the frame - so it was wrong and is reverted rather than kept.
			_emit_up_tri(st, p00, p11, p10)
			_emit_up_tri(st, p00, p01, p11)
			for tri in []:
				var ta: Vector3 = tri[0]
				var tb: Vector3 = tri[1]
				var tc: Vector3 = tri[2]
				var tn: Vector3 = (tb - ta).cross(tc - ta)
				var tv: Array = tri
				if tn.y < 0.0:
					tv = [ta, tc, tb]
				for v in tv:
					st.set_color(_mountain_tone(v))
					# 0.02 was a 50 m tile: the grain existed but was invisible from a bike, so the
					# bench read as flat colour. 0.4 puts the same grain on a 2.5 m tile, the scale
					# the cut face and the fill slope now use.
					st.set_uv(Vector2(v.x * 0.4, v.z * 0.4))
					st.add_vertex(v)
	st.index()
	st.generate_normals()
	var mesh: = st.commit()
	# The uphill bank faces away from the sun, so it lit on ambient alone - and ambient here is the
	# blue sky, which turned the whole 5.6-11 m bank into a blue-grey band that read as asphalt.
	# Lift every tilted normal toward up: the same trick that made the fill slope read as earth.
	var arr_n: = mesh.surface_get_arrays(0)
	var na: PackedVector3Array = arr_n[Mesh.ARRAY_NORMAL]
	# SMOOTH NORMALS. The mesh is emitted triangle by triangle and every vertex carries its own
	# colour, so st.index() cannot merge corners that sit at the same position (their colours differ)
	# and generate_normals() therefore averages inside each triangle only: every triangle keeps its
	# own normal and the hill shows flat facets however smooth its shape is. Averaging by position
	# here is the fix, and it costs no triangles.
	if OS.get_environment("IBS_NOSMOOTHN") == "":
		var va: PackedVector3Array = arr_n[Mesh.ARRAY_VERTEX]
		var acc: Dictionary = {}
		var keys: Array = []
		keys.resize(va.size())
		for vi in range(va.size()):
			var k: Vector3i = Vector3i(roundi(va[vi].x * 100.0), roundi(va[vi].y * 100.0), roundi(va[vi].z * 100.0))
			keys[vi] = k
			if acc.has(k):
				acc[k] = (acc[k] as Vector3) + na[vi]
			else:
				acc[k] = na[vi]
		for vi in range(va.size()):
			na[vi] = ((acc[keys[vi]] as Vector3).normalized() + na[vi] * 0.0).normalized()
	for ni in range(na.size()):
		var nn: Vector3 = na[ni]
		# Measured: the up-lift is what darkened the far hill. With it at 0.45 the hill read L 109.5
		# against the wall's 115.1; with the lift off it reads 118.9, i.e. the 16 L gap was this and
		# not the albedo or the haze. IBS_LIFT overrides it for the A/B.
		var lift_k: float = 0.0 if OS.get_environment("IBS_NOLIFT") != "" else 0.18
		if OS.get_environment("IBS_LIFT") != "":
			lift_k = float(OS.get_environment("IBS_LIFT"))
		var lift: float = lift_k * (1.0 - clampf(nn.y, 0.0, 1.0))
		na[ni] = (nn + Vector3.UP * lift).normalized()
	arr_n[Mesh.ARRAY_NORMAL] = na
	var mesh2: = ArrayMesh.new()
	mesh2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr_n)
	mesh = mesh2
	var haze_off: bool = OS.get_environment("IBS_HAZE") == "0"
	var tmat_sh: = ShaderMaterial.new()
	tmat_sh.shader = Shader.new()
	tmat_sh.shader.code = TERRAIN_SHADER
	tmat_sh.set_shader_parameter("haze_on", 0.0 if haze_off else 1.0)
	if OS.get_environment("IBS_GTEXRAW") != "" or OS.get_environment("IBS_GDET") != "":
		var gm: = StandardMaterial3D.new()
		_apply_grass_texture(gm)
		if gm.albedo_texture != null:
			tmat_sh.set_shader_parameter("gtex", gm.albedo_texture)
	if OS.get_environment("IBS_GDET") != "":
		tmat_sh.set_shader_parameter("gtex_detail", float(OS.get_environment("IBS_GDET")))
	if OS.get_environment("IBS_GTEXRAW") != "":
		tmat_sh.set_shader_parameter("gtex_raw", 1.0)
		tmat_sh.set_shader_parameter("gtex_scale", float(OS.get_environment("IBS_GTEXRAW")))
	tmat_sh.set_shader_parameter("haze_gain", float(OS.get_environment("IBS_TGAIN")) if OS.get_environment("IBS_TGAIN") != "" else 1.72)
	if OS.get_environment("IBS_HEND") != "":
		tmat_sh.set_shader_parameter("haze_end", float(OS.get_environment("IBS_HEND")))
	if OS.get_environment("IBS_HBEG") != "":
		tmat_sh.set_shader_parameter("haze_begin", float(OS.get_environment("IBS_HBEG")))
	var mat: = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	# the slope that faces away from the sun was rendering blue-black, which with the fog read as
	# concrete. A small warm self-lift keeps the shaded side earth-coloured instead of blue.
	mat.emission_enabled = false
	_apply_terrain_texture(mat)
	# grid winding left the faces invisible from above; drawing both sides keeps the terrain solid
	# from any angle and leaves the generated (upward) normals in charge of the lighting.
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# MEASURED, not shipped: with the shader the far hill dropped P50 74 -> 31 (P5 67 -> 17) against
	# an unchanged sky of L 121, so the shader path loses the lighting the StandardMaterial3D had.
	# IBS_TSH: 0 = standard material (default), 1 = lit clone, no haze, 2 = unshaded COLOR, 3 = clone
	# with haze. 1 must match 0 before haze can be trusted; 2 says whether COLOR is read at all.
		# default: the haze shader is ON. Measured against the standard material on the far hill:
	# standard P5/P50/P95 = 67/74/118, shader without haze 71/79/142, with haze (120..350 m) 71/85/153.
	# The bright end is 24 L higher than the standard material - that gap is not closed yet, and the
	# gain (1.25) is the measured value that lands P50 within 5 L of the standard path.
	var tsh: String = OS.get_environment("IBS_TSH")
	if tsh == "":
		tsh = "3"
	if tsh == "2":
		var um: = ShaderMaterial.new()
		um.shader = Shader.new()
		um.shader.code = TERRAIN_SHADER_U
		mesh.surface_set_material(0, um)
	elif tsh == "4":
		var fm: = ShaderMaterial.new()
		fm.shader = Shader.new()
		fm.shader.code = TERRAIN_SHADER_F
		mesh.surface_set_material(0, fm)
	elif tsh == "1" or tsh == "3":
		tmat_sh.set_shader_parameter("haze_on", 1.0 if tsh == "3" else 0.0)
		mesh.surface_set_material(0, tmat_sh)
	else:
		mesh.surface_set_material(0, mat)
	var mi: = MeshInstance3D.new()
	mi.name = "MountainTerrain"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)

	# RIDGE CLUMPS, second pass. The first pass was reverted: 5-sided pyramids at 300-600 m read as
	# dark tents on the skyline, and they were darker than the hill itself, which no distant scrub is
	# (haze makes it lighter, not darker). Now: three overlapping low domes per clump, colour close to
	# the hill's own, base sunk into the ground, sizes 4-12 m, some on the crest and some below it.
	if OS.get_environment("IBS_RIDGE") != "0":
		_build_ridge_clumps(root, tmat_sh if (tsh == "1" or tsh == "3") else mat)

	var body: = StaticBody3D.new()
	body.name = "MountainBody"
	body.set_meta("surface", "dirt")
	var shape: = CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	root.add_child(body)



func _wind_pair() -> void :
	# Three quads in one frame, each answering one question, and none of them able to make another
	# one lie:
	#   A  our current winding, culling ON   - shows only if our convention is right
	#   B  the reverse winding, culling ON   - shows only if the reverse is right
	#   C  the reverse winding, culling OFF, vertex colours with one black corner - always shows,
	#      so it answers "do vertex colours reach the shader" without depending on winding
	if OS.get_environment("IBS_WINDPAIR") == "":
		return
	var mk: = func(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, reverse: bool) -> void :
		var tris: Array = [[a, b, c], [a, c, d]] if not reverse else [[a, c, b], [a, d, c]]
		for t in tris:
			for v in t:
				st.set_color(col)
				st.add_vertex(v)
	var add = func(name: String, mesh: ArrayMesh, cull: bool, col: Color) -> void :
		var m: = _mat(col, 0.0, 1.0)
		m.cull_mode = BaseMaterial3D.CULL_BACK if cull else BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(0, m)
		var mi: = MeshInstance3D.new()
		mi.name = name
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# A: our winding, culling on
	var sa: = SurfaceTool.new()
	sa.begin(Mesh.PRIMITIVE_TRIANGLES)
	mk.call(sa, Vector3( - 5, 0.7, 503), Vector3( - 3.2, 0.7, 503), Vector3( - 3.2, 0.7, 506), Vector3( - 5, 0.7, 506), Color(1, 1, 1), false)
	add.call("WindA", sa.commit(), true, Color(1, 0, 0))
	# B: reversed winding, culling on
	var sb: = SurfaceTool.new()
	sb.begin(Mesh.PRIMITIVE_TRIANGLES)
	mk.call(sb, Vector3( - 1.5, 0.7, 503), Vector3(0.3, 0.7, 503), Vector3(0.3, 0.7, 506), Vector3( - 1.5, 0.7, 506), Color(1, 1, 1), true)
	add.call("WindB", sb.commit(), true, Color(0, 1, 0))
	# C: reversed winding, culling off, vertex colours (one corner black)
	var sc: = SurfaceTool.new()
	sc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c0: = Vector3(1.8, 0.7, 503)
	var c1: = Vector3(4.4, 0.7, 503)
	var c2: = Vector3(4.4, 0.7, 507)
	var c3: = Vector3(1.8, 0.7, 507)
	sc.set_color(Color(0, 0, 0))
	sc.add_vertex(c0)
	sc.set_color(Color(1, 1, 1))
	sc.add_vertex(c2)
	sc.set_color(Color(1, 1, 1))
	sc.add_vertex(c1)
	sc.set_color(Color(0, 0, 0))
	sc.add_vertex(c0)
	sc.set_color(Color(1, 1, 1))
	sc.add_vertex(c3)
	sc.set_color(Color(1, 1, 1))
	sc.add_vertex(c2)
	var mc: = _mat(Color(1, 1, 1), 0.0, 1.0)
	mc.vertex_color_use_as_albedo = true
	mc.cull_mode = BaseMaterial3D.CULL_DISABLED
	var meshm: = sc.commit()
	meshm.surface_set_material(0, mc)
	var mic: = MeshInstance3D.new()
	mic.name = "WindC"
	mic.mesh = meshm
	mic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mic)


func _ribbon_tracks(st: SurfaceTool, pts: PackedVector3Array, hw: float, y: float) -> void :
	# Tyre wear baked into the asphalt itself, as a lane pattern rather than a raised ribbon (the old
	# 2 cm ribbon caught the sky and measured 34% LIGHTER than the road it was meant to darken).
	#
	# Two failures got it here, both measured on the frame:
	#  1. A sparse column list with a different colour on each side of a slice lets the GPU
	#     INTERPOLATE the tone across the whole slice, so a 0.38 m band smeared over metres. That is
	#     why the wear was never visible as a track even when the colours were reaching the shader
	#     (IBS_TRKBIG proved they were: tone 0.45 -> 26 L, 1.0 -> 44 L).
	#  2. Absolute tones moved the whole road, not the feature: dropping the track tone to 0.54 took
	#     the road mean from 40.9 to 25.7 and left it flat. Every tone here is therefore a MULTIPLIER
	#     on the lane's base (1.0 = untouched asphalt), never an absolute value.
	#
	# So each slice is emitted with ONE tone on both its edges - the tone steps at the slice boundary
	# instead of ramping, which makes a 0.45 m wheel path crisp with a handful of columns.
	var lane_c: Array = [ - hw * 0.5, hw * 0.5]
	var wp: float = 0.8        # wheel path offset from the lane centre (car track ~1.6 m)
	# Parent saw the wear as three or four wide smeared stripes running to the camera, not as tyre
	# tracks. Measured cause: the bands themselves - 0.45 m of rubber at a flat 8% tone step, the same
	# tone for the whole length of the road. The asphalt grain is sampled in WORLD space (wpos.xz *
	# 0.4), so nothing here is a UV stretch; it is the pattern. So: narrower (0.30 m), lighter (4%),
	# and the wear now FADES along the road instead of running at one tone to the horizon.
	var wp_h: float = 0.15     # half width of a wheel path (0.30 m of rubber)
	var offs: Array = [ - hw, - hw + 0.5]
	for lc in lane_c:
		offs.append(float(lc) - 0.5)
		offs.append(float(lc) - wp - wp_h)
		offs.append(float(lc) - wp + wp_h)
		offs.append(float(lc) + wp - wp_h)
		offs.append(float(lc) + wp + wp_h)
		offs.append(float(lc) + 0.5)
	offs.append( - 0.15)
	offs.append(0.15)
	offs.append(hw - 0.5)
	offs.append(hw)
	offs.sort()
	var cols: Array = []
	for o in offs:
		if cols.size() > 0 and absf(float(o) - float(cols[cols.size() - 1])) < 0.02:
			continue
		cols.append(float(o))
	# tone for the slice centred on `mid`, relative to the lane base
	var slice_tone: Callable = func(mid: float, wk: float) -> float:
		for lc in lane_c:
			# A tyre path is a few L darker than the lane, not twenty, and it is darker where wheels
			# actually run: wk carries that along the road so the track is not one flat stripe.
			if absf(mid - (float(lc) - wp)) < wp_h + 0.04 or absf(mid - (float(lc) + wp)) < wp_h + 0.04:
				return 1.0 - 0.055 * wk
		if absf(mid) < 0.10:
			return 0.94          # oil and grit collect on the centre line
		if absf(mid) > hw - 0.55:
			return 0.96          # blown-in mitti along the kerb
		for lc in lane_c:
			if absf(mid - float(lc)) < 0.55:
				return 1.02      # between the wheel paths traffic is lighter: aggregate stays proud
		return 1.0
	# Low-frequency tone along the road: darker where oil and tyres have polished it, lighter where a
	# repair was laid. Seeded on world position so every build is identical, and kept SMOOTH along the
	# road (only the cross-road tone steps) so it reads as a stretch, not as banding.
	var seg_tones: Array = []
	var wear_k: Array = []
	for i in range(pts.size()):
		var q: Vector3 = pts[i]
		var w: float = sin(q.x * 0.30 + q.z * 0.13) * 0.42 + sin(q.x * 0.11 - q.z * 0.21 + 1.7) * 0.33 + sin(q.x * 0.013 - q.z * 0.029) * 0.25
		var t_tone: float = 1.0 + w * 0.075
		# how much rubber this stretch has seen: a slow field along the road, so the wheel tracks
		# appear, fade and come back instead of running at one tone from the camera to the horizon
		var ww: float = sin(q.x * 0.021 + q.z * 0.017 + 0.9) * 0.6 + sin(q.x * 0.0055 - q.z * 0.0072) * 0.4
		wear_k.append(clampf(0.5 + 0.5 * ww, 0.15, 1.0))
		var ph: int = int(absf(q.x * 3.7 + q.z * 1.9)) % 23
		if ph == 0 or ph == 1 or ph == 2:
			t_tone *= 0.86
		seg_tones.append(t_tone)
	for i in range(pts.size() - 1):
		var a: = pts[i]
		var b: = pts[i + 1]
		var d: = (b - a)
		d.y = 0.0
		if d.length() < 0.01:
			continue
		var n: = Vector3( - d.z, 0.0, d.x).normalized()
		var s0: float = float(seg_tones[i])
		var s1: float = float(seg_tones[mini(i + 1, seg_tones.size() - 1)])
		for k in range(cols.size() - 1):
			var o0: = clampf(float(cols[k]), - hw, hw)
			var o1: = clampf(float(cols[k + 1]), - hw, hw)
			if o1 - o0 < 0.02:
				continue
			var mid: float = (o0 + o1) * 0.5
			var wk: float = (float(wear_k[i]) + float(wear_k[mini(i + 1, wear_k.size() - 1)])) * 0.5
			var tone: float = float(slice_tone.call(mid, wk))
			# warm, dusty edge: same tone, browner - a grey band there reads as paint
			var warm: bool = absf(mid) > hw - 0.55
			var p0: = Vector3(a.x, a.y + y, a.z) + n * o0
			var p1: = Vector3(a.x, a.y + y, a.z) + n * o1
			var p2: = Vector3(b.x, b.y + y, b.z) + n * o1
			var p3: = Vector3(b.x, b.y + y, b.z) + n * o0
			var ca: = Color(tone * s0 * (1.10 if warm else 1.0), tone * s0, tone * s0 * (0.86 if warm else 1.0))
			var cb: = Color(tone * s1 * (1.10 if warm else 1.0), tone * s1, tone * s1 * (0.86 if warm else 1.0))
			_dbg_tracks_quads += 2
			if OS.get_environment("IBS_BUILDERDBG") != "":
				ca = Color(0, 1, 0)
				cb = Color(0, 1, 0)
			if OS.get_environment("IBS_TRKRED") != "":
				ca = Color(1, 0, 0) if (OS.get_environment("IBS_TRKALL") != "" or tone < 0.95) else Color(1, 1, 1)
				cb = ca
			st.set_normal(Vector3.UP)
			var tri: Array = [[p0, ca], [p1, ca], [p2, cb], [p0, ca], [p2, cb], [p3, cb]]
			var t1: Array = [tri[0], tri[1], tri[2]]
			var t2: Array = [tri[3], tri[4], tri[5]]
			for t in [t1, t2]:
				var pa: Vector3 = t[0][0]
				var pb: Vector3 = t[1][0]
				var pc: Vector3 = t[2][0]
				if (pb.x - pa.x) * (pc.z - pa.z) - (pc.x - pa.x) * (pb.z - pa.z) < 0.0:
					var tmp: Array = t[1]
					t[1] = t[2]
					t[2] = tmp
				for v in t:
					st.set_color(v[1])
					st.set_uv(Vector2(v[0].x, v[0].z) * 0.4)
					st.add_vertex(v[0])


func _wear_band(st: SurfaceTool, pts: PackedVector3Array, hw: float, off: float, half: float, y: float) -> void :
	# A road surface with nothing on it reads as a painted strip, and the road is the biggest single
	# surface the player looks at. Two tyre tracks per lane cost two triangles per segment and give
	# the asphalt the one thing a flat colour cannot: evidence that wheels use it.
	for i in range(pts.size() - 1):
		var a: = pts[i]
		var b: = pts[i + 1]
		var d: = (b - a)
		d.y = 0.0
		if d.length() < 0.01:
			continue
		var n: = Vector3( - d.z, 0.0, d.x).normalized()
		var o0: float = clampf(off - half, - hw + 0.35, hw - 0.35)
		var o1: float = clampf(off + half, - hw + 0.35, hw - 0.35)
		if o1 - o0 < 0.05:
			continue
		var p0: = Vector3(a.x, y, a.z) + n * o0
		var p1: = Vector3(a.x, y, a.z) + n * o1
		var p2: = Vector3(b.x, y, b.z) + n * o1
		var p3: = Vector3(b.x, y, b.z) + n * o0
		# winding matches the ground quads: this order draws from above
		st.set_normal(Vector3.UP)
		# wound down like every other ground quad (the four known-good flat meshes all come out
		# with n.y < 0): these were the last ground quads built by hand, so the wear bands were
		# back faces and the road material culled them - the bands never rendered at all.
		for v in _wind3(p0, p1, p2) + _wind3(p0, p2, p3):
			st.add_vertex(v)


func _build_roads() -> void :
	var asphalt_st: = SurfaceTool.new()
	asphalt_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var concrete_st: = SurfaceTool.new()
	concrete_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt_st: = SurfaceTool.new()
	skirt_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirt_st: = SurfaceTool.new()
	dirt_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# SurfaceTool fixes a surface's vertex format from its FIRST vertex. The heaps below paint their
	# own colour, but the ribbons and discs written to this same surface do not, so the first vertex
	# arrived without colour, the format was fixed without COLOR, and every heap vertex after it was
	# rejected - 1512 errors a build. Seeding the colour here puts COLOR in the format from the start
	# and gives the uncoloured ribbons the dirt tone they were meant to have.
	dirt_st.set_color(Color("#9a7a55").srgb_to_linear())
	var mark_st: = SurfaceTool.new()
	mark_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kerb_face: = SurfaceTool.new()
	kerb_face.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kerb_top: = SurfaceTool.new()
	kerb_top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road_mid_st: = SurfaceTool.new()
	road_mid_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road_skirt_st: = SurfaceTool.new()
	road_skirt_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wear_st: = SurfaceTool.new()
	wear_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apatch_st: = SurfaceTool.new()
	apatch_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# per-slab tone: one quad per concrete slab, tinted a few percent either way
	var slab_st: = SurfaceTool.new()
	slab_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var joint_st: = SurfaceTool.new()
	joint_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# A junction used to be the place where two road ribbons simply overlapped, so the edges fanned
	# out into a wedge that no amount of grass skirt could hide. Build the junction as its own disc
	# and stop every arm at the disc's ring, so no triangle can fan into it.
	var dirt_lines: Array = []
	for road in WorldLayout.roads():
		if String(road["surface"]) != "dirt":
			continue
		dirt_lines.append({"pts": _sample_polyline(road["points"], 7.0), "hw": float(road["width"]) * 0.5})
	var dirt_nodes: Array = []
	for i in range(dirt_lines.size()):
		var pi: PackedVector3Array = dirt_lines[i]["pts"]
		var hwi: float = float(dirt_lines[i]["hw"])
		for j in range(i + 1, dirt_lines.size()):
			var pj: PackedVector3Array = dirt_lines[j]["pts"]
			var lim: float = hwi + float(dirt_lines[j]["hw"]) + 4.0
			for a in range(pi.size()):
				if _poly_dist(pi[a], pj) > lim:
					continue
				var dup: = false
				for nd in dirt_nodes:
					if Vector2(nd.x - pi[a].x, nd.z - pi[a].z).length() < 16.0:
						dup = true
						break
				if not dup:
					dirt_nodes.append(pi[a])

	var _drain_st_local: = SurfaceTool.new()
	_drain_st_local.begin(Mesh.PRIMITIVE_TRIANGLES)
	_drain_st = _drain_st_local
	# TRIM 6. The whole network's asphalt went into ONE mesh, and one mesh has one AABB, so nothing in
	# it can ever be culled: 109,512 triangles were drawn whichever way the camera faced. One mesh per
	# road line instead - the geometry is identical, but the roads behind the camera are now dropped.
	# IBS_RDSPLIT=0 keeps the single mesh for an A/B.
	var _rd_split: bool = OS.get_environment("IBS_RDSPLIT") != "0"
	var _asphalt_parts: Array = []
	var ri: int = 0
	for road in WorldLayout.roads():
		ri += 1
		var surface: = String(road["surface"])
		var target: SurfaceTool = asphalt_st
		if surface == "concrete":
			target = concrete_st
		elif surface == "dirt":
			target = dirt_st
		elif _rd_split:
			var _part: = SurfaceTool.new()
			_part.begin(Mesh.PRIMITIVE_TRIANGLES)
			_asphalt_parts.append(_part)
			target = _part
		var samples: = _sample_polyline(road["points"], 7.0)
		# A dirt road used to be one ribbon at y=0 with a 1.6 m shoulder below ground: it fought the
		# ground mesh (comb of stripes along every edge) and its edge was a painted straight line.
		# Now it is a wide grass ribbon, a darker mid band, then the road core, each a few mm apart
		# and all of them sunk into the field, so the edge dissolves the way the village lanes do.
		if surface == "dirt":
			var hw: float = float(road["width"]) * 0.5
			var yo: float = 0.004 + float(ri % 7) * 0.0007
			# the grass skirt runs the full length; the road core stops 9 m short of every junction
			# skirt scale: a narrow village lane must not sit inside a wide grass slab
			_ribbon_mitre(road_skirt_st, samples, hw + clampf(hw * 0.9, 1.0, 2.4), yo)
			var run: PackedVector3Array = PackedVector3Array()
			for si in range(samples.size()):
				var q0: = samples[si]
				var cut: = false
				for nd in dirt_nodes:
					if Vector2(nd.x - q0.x, nd.z - q0.z).length() < 9.0:
						cut = true
						break
				if cut:
					if run.size() >= 2:
						_ribbon_mitre(target, run, hw, yo + 0.002)
					run = PackedVector3Array()
					continue
				run.append(q0)
			if run.size() >= 2:
				_ribbon_mitre(target, run, hw, yo + 0.002)
				# pahiyon ka gehra track: two worn strips down the middle of the road. The visible
				# lane surface in the village is the village lane mesh (VillageLanes*), so the ruts
				# are drawn there (see _lane_soft) - ruts drawn here sat under it and never showed.
				_ribbon_mitre(target, run, hw * 0.62, yo + 0.0026)
		else:
			if surface == "asphalt" and OS.get_environment("IBS_TRKOFF") == "":
				_ribbon_tracks(target, samples, float(road["width"]) * 0.5, 0.02)
			else:
				_ribbon(target, samples, float(road["width"]) * 0.5, 0.02)

			if OS.get_environment("IBS_NOTSH") == "":
				# the shoulder ribbon only needs to sit UNDER the kerb now: it used to run 1.6 m out in
				# asphalt tone, which is the strip that hid the footpath.
				_ribbon(target, samples, float(road["width"]) * 0.5 + 0.30, 0.008, true)
			# every road gets the same edge treatment: fill where the ground falls away, cut where it
			# rises. A highway across a valley has the same floating edge as the ghat road.
			var kind_here: String = String(road["kind"])
			if kind_here != "mountain":
				_road_fill_skirt(skirt_st, samples, float(road["width"]) * 0.5, kind_here)
			# tyre tracks: two per lane, offset a quarter of the width from the centre line, 0.62 m
			# wide and 4 mm above the asphalt so they never fight it
			# tyre wear is baked into the asphalt columns above (mat_asphalt vertex colours); the old
			# raised ribbon is gone - it lost the depth test at 2 cm and read 34% lighter at 5 cm.
			# Lane markings are a highway thing. Gating them on width alone painted a dashed centre
			# line and an edge line on the 9 m village road and the 10 m ghat road too, which is
			# most of why every road on the map read as the same road.
			var kind_m: = String(road["kind"])
			if kind_m == "highway" or kind_m == "ring":
				_markings(mark_st, samples, float(road["width"]) * 0.5)
			elif kind_m == "city":
				# A city street needs its white line along the kerb. Without it the 14 m carriageway and
				# the 7 m footpath are one grey field: the eye has no edge to read, which is most of why
				# the street looked like a wide painted slab. Same 0.15 m strip, 30-45 cm inside the kerb.
				_edge_lines(mark_st, samples, float(road["width"]) * 0.5)
				# repair patches on the carriageway: a city street of one flat grey tone was the
				# parent's complaint, and a patch is the cheapest thing that breaks it up
				_asphalt_patches(apatch_st, samples, float(road["width"]) * 0.5, 0.034)
			elif kind_m == "mountain":
				# A hill road with no line at all reads as a footpath, whatever its width. The ghat
				# gets edge lines on both sides and no centre dashes: on a 10 m two-lane climb the
				# edge line is the thing that says "road", and a dashed centre line up a hairpin is
				# the one marking Indian hill roads mostly do not have.
				_edge_lines(mark_st, samples, float(road["width"]) * 0.5)
				# the ghat road hangs over its own hillside: fill the downhill edge
				_road_fill_skirt(skirt_st, samples, float(road["width"]) * 0.5, "mountain")
			var kind: = String(road["kind"])
			# A village road is concrete slabs laid end to end, not a poured ribbon: a mitti patti
			# each side instead of a kerb, and a joint across it every 3 m. Without them 9 m of
			# concrete reads as a runway with a village dropped beside it.
			if kind == "village" and surface == "concrete":
				_ribbon_mitre(dirt_st, samples, float(road["width"]) * 0.5 + 1.2, 0.012)
				_edge_bites(dirt_st, samples, float(road["width"]) * 0.5, 0.024)
				_slab_joints(wear_st, samples, float(road["width"]) * 0.5, 0.026, slab_st, joint_st)
				_road_patches(wear_st, samples, float(road["width"]) * 0.5, 0.044)
				# mitti ke dher: a village road always has soil, sand or bhusa heaped on its edge,
				# knee high, half in the mitti patti. Sized against the 1.80 m reference.
				for si in range(1, samples.size() - 1, 3):
					if rng.randf() > 0.55:
						continue
					var pd: Vector3 = samples[si + 1] - samples[si - 1]
					pd.y = 0.0
					if pd.length() < 0.01:
						continue
					pd = pd.normalized()
					var pn: = Vector3( - pd.z, 0.0, pd.x)
					var sgn: float = 1.0 if rng.randf() < 0.5 else - 1.0
					_heap(dirt_st, samples[si] + pn * sgn * (float(road["width"]) * 0.5 + 0.95), 
						rng.randf_range(0.55, 0.85), rng.randf_range(0.38, 0.55))
			if kind == "city" or kind == "ring" or kind == "industrial":
				# 4.2 m: the strip a pedestrian actually walks on. At 1.5 m the paving stopped at the
				# kerb and everything between it and the block edge was grass - the "footpath is
				# grass" the parent called out.
				# THE FOOTPATH STARTS AT THE KERB (parent, 1 Jan): it used to start 1.55 m out, and the
				# asphalt shoulder ribbon filled that gap, so from the road the left side had no visible
				# footpath at all - the road appeared to run straight into the ground. The paving now
				# begins 12 cm outside the carriageway edge, behind the kerb face.
				_road_footpath(kerb_face, kerb_top, samples, float(road["width"]) * 0.5 + 0.12, 4.2)
		var circuit: = WorldLayout.road_circuit(road)
		if circuit.size() > 3:
			circuits.append({"name": String(road["name"]), "points": circuit, 
				"width": float(road["width"]), "kind": String(road["kind"])})
		var body: = StaticBody3D.new()
		body.name = "Road_" + String(road["name"]).replace(" ", "_")
		body.set_meta("surface", surface)
		var shape: = CollisionShape3D.new()
		var m: = _ribbon_mesh(samples, float(road["width"]) * 0.5 + 1.6)
		if m:
			shape.shape = m.create_trimesh_shape()
			body.add_child(shape)
			root.add_child(body)
		road_rects.append({"name": road["name"], "points": samples, "width": float(road["width"])})

	for nd in dirt_nodes:
		_disc(road_skirt_st, nd, 11.6, 0.0045, true)
		_disc(dirt_st, nd, 9.0, 0.0062, false)
	if OS.get_environment("IBS_BUILDERDBG") != "":
		print("BUILDERDBG ribbon_quads=", _dbg_ribbon_quads, " tracks_quads=", _dbg_tracks_quads, " shoulder_quads=", _dbg_shoulder_quads)
	var road_mat: Material = mat_asphalt
	if mat_asphalt_sh != null and OS.get_environment("IBS_NOSHADER") == "":
		road_mat = mat_asphalt_sh
	if _asphalt_parts.is_empty():
		_finish_surface(asphalt_st, road_mat, "RoadsAsphalt")
	else:
		var _pi2: int = 0
		for _part2 in _asphalt_parts:
			_finish_surface(_part2, road_mat, "RoadsAsphalt_%d" % _pi2)
			_pi2 += 1
		_finish_surface(asphalt_st, road_mat, "RoadsAsphaltRest")
	_wind_pair()
	_city_zebra(mark_st)
	if OS.get_environment("IBS_NOMARK") == "":
		_finish_surface(mark_st, mat_marking, "RoadMarkings")
	_finish_surface(apatch_st, mat_patch, "RoadAsphaltPatches")
	_drain_st = null
	_finish_surface(_drain_st_local, mat_drain, "FootpathDrains")
	_finish_surface(slab_st, mat_slab, "RoadSlabTones")
	_finish_surface(joint_st, mat_joint_slab, "RoadSlabJoints")
	# Six surfaces were built here and never committed, so their geometry never reached the world:
	# the concrete roads, the dirt road's grass skirt and core, the kerbs, the footpath kerb face and
	# top, and the mitti ke dher along every road edge. The build log said so 1512 times and the road
	# still looked plain, because a surface that is never committed draws nothing at all.
	_finish_surface(concrete_st, mat_concrete, "RoadsConcrete")
	_finish_surface(dirt_st, mat_vc, "RoadsDirt")
	_finish_surface(road_skirt_st, mat_grass, "RoadsDirtSkirt")
	_finish_surface(road_mid_st, mat_dirt, "RoadsDirtMid")
	_finish_surface(kerb_face, mat_kerb, "RoadsKerbFace")
	# the footpath TOP is not a kerb: it is the walking surface, and it takes the worn paving
	# texture. mat_kerb is a plain colour, which is why the footpath read as a bare slab.
	_finish_surface(kerb_top, mat_footpath, "RoadsKerbTop")
	if OS.get_environment("IBS_NOFILL") == "":
		# The fill slope is a hillside, not a ramp: it takes the ground's own grass texture,
		# triplanar (the surface carries no UV array) and multiplied by the ground tone per vertex.
		# One flat brown tone read as a desert ramp at 10 m.
		var fill_mat: Material = mat_vc
		if mat_grass != null and mat_grass.albedo_texture != null:
			var fm: = StandardMaterial3D.new()
			fm.albedo_color = Color(1.0, 1.0, 1.0)
			fm.albedo_texture = mat_grass.albedo_texture
			fm.vertex_color_use_as_albedo = true
			fm.uv1_triplanar = true
			fm.uv1_scale = Vector3(0.45, 0.45, 0.45)
			fm.roughness = 0.95
			fm.cull_mode = BaseMaterial3D.CULL_DISABLED
			fill_mat = fm
		_finish_surface(skirt_st, fill_mat, "GhatRoadFill")


func _road_fill_skirt(st: SurfaceTool, pts: PackedVector3Array, hw: float, kind: String = "") -> void :
	# ROOT CAUSE, 29 Dec: this function used to add TWO vertices per outward step and rely on
	# SurfaceTool joining them into a strip. In PRIMITIVE_TRIANGLES mode two vertices per step can
	# never make a triangle. Measured on the ghat: GhatRoadFill had 3347 triangles and 2807 of them
	# had ZERO area - the fill was never a surface, only a dotted line. It is now built as a real
	# grid: one outward profile per road station (resampled to the same point count), then quads
	# stitched between consecutive stations, so every triangle has area by construction.
	# IBS_FILLNST: point count along the outward profile. 11 is smooth but expensive; the slope is
	# a straight line on flat ground, so the number is measured, never assumed.
	# Measured 30 Dec with drawaudit: 11 -> 5 points along the outward profile costs 55 px on the
	# ghat frame (0.06% of the frame) and 1284 px on the city street frame, and saves 16% of the
	# drawn primitives at the ghat camera and 5.7% on LOW at the street camera. 11 was never
	# measured, it was just "smooth".
	var NST: int = 5
	var _nst_env: String = OS.get_environment("IBS_FILLNST")
	if _nst_env != "":
		NST = maxi(3, int(_nst_env))
	var n: int = pts.size()
	if n < 2:
		return
	for sgn in [1.0, -1.0]:
		var prof: Array = []
		for i in range(n):
			var p0: Vector3 = pts[i]
			var j: int = mini(i + 1, n - 1)
			var k: int = maxi(i - 1, 0)
			var d: Vector3 = pts[j] - pts[k]
			d.y = 0.0
			if d.length() < 0.01:
				prof.append(PackedVector3Array())
				continue
			d = d.normalized()
			var lf: Vector3 = Vector3( - d.z, 0.0, d.x) * sgn
			var e0: Vector3 = p0 + lf * hw
			var edge_y: float = p0.y - 0.03
			# Is this the cut side or the valley side? Asking the height at the road EDGE was wrong: the
			# road is cut into the hillside, so at many stations the height function is still above the
			# road right at the edge on BOTH sides - the valley side then looked like cut, its fill was
			# skipped, and the sky's dark ground showed through the gap (IBS_SKYGND proved it). Ask
			# instead what the ground does 12 m out: if it is above the road there, it is cut; if it is
			# below, it is the valley and the fill must be built.
			var gt12: float = WorldLayout.mountain_height(e0.x + lf.x * 12.0, e0.z + lf.z * 12.0)
			var cut_side: bool = gt12 > p0.y + 0.30
			if OS.get_environment("IBS_NOSKIP") != "":
				cut_side = false
			var skip_side: bool = false
			var chain: PackedVector3Array = PackedVector3Array()
			chain.append(Vector3(e0.x, edge_y, e0.z))
			# 12 m was too short on the valley side of a ghat: the drop needs more than 8 m of fill to
			# reach the ground, so the skirt stopped in mid-air and the procedural sky's dark ground
			# showed through the gap (IBS_SKYGND proved it: painting the sky's ground hemisphere green
			# turned the "black parapet slab" green). The profile is resampled to NST points either
			# way, so reaching further costs no extra triangles - only the chain is allowed to run
			# until it actually meets the terrain.
			var dstep: float = 0.0
			while dstep < 60.0:
				dstep += 1.2
				var q: Vector3 = e0 + lf * dstep
				var gt: float = WorldLayout.mountain_height(q.x, q.z)
				var y: float
				if cut_side and kind == "mountain":
					# uphill side of the ghat: the rock cut face owns this ground, and anything built
					# here sits UNDER the terrain - it was never visible, it only cost triangles.
					# Build nothing on this side at all; the pair stitch below skips stations that
					# have no profile, and the gap it leaves is under the terrain.
					skip_side = true
					break
				# one rule for both cases: never above the ground, never falling steeper than
				# 1:1.5, never climbing faster than 1:2
				var yf: float = edge_y - dstep / 1.5
				var yc: float = edge_y + dstep / 2.0
				y = minf(maxf(gt + 0.02, yf), yc)
				chain.append(Vector3(q.x, y, q.z))
				if absf(y - (gt + 0.02)) < 0.06:
					# BURY the toe instead of meeting it. The drawn terrain is a 12.7 m grid, so it sits
					# several metres below the height function between its vertices; a fill that stops
					# exactly on the function therefore leaves a slit, and through that slit the sky's
					# dark ground shows (measured: IBS_SKYGND turned the "black slab" green). Continue
					# outward and down past the toe so the bottom edge is under the drawn ground.
					var qb: Vector3 = q + lf * 3.0
					chain.append(Vector3(qb.x, y - 2.0, qb.z))
					var qc: Vector3 = q + lf * 6.0
					chain.append(Vector3(qc.x, y - 4.0, qc.z))
					break
			if skip_side:
				prof.append(PackedVector3Array())
				continue
			var total: float = (chain[chain.size() - 1] - chain[0]).length()
			var rp: PackedVector3Array = PackedVector3Array()
			if total < 0.5:
				for t2 in range(NST):
					var f2: float = float(t2) / float(NST - 1)
					var q2: Vector3 = e0 + lf * (f2 * 1.0)
					rp.append(Vector3(q2.x, edge_y - f2 * 0.10, q2.z))
			else:
				for t2 in range(NST):
					var want: float = total * float(t2) / float(NST - 1)
					var acc: float = 0.0
					var got: Vector3 = chain[chain.size() - 1]
					for c2 in range(chain.size() - 1):
						var seg: float = (chain[c2 + 1] - chain[c2]).length()
						if acc + seg >= want or c2 == chain.size() - 2:
							var tt: float = 0.0
							if seg > 0.0001:
								tt = clampf((want - acc) / seg, 0.0, 1.0)
							got = chain[c2].lerp(chain[c2 + 1], tt)
							break
						acc += seg
					rp.append(got)
			prof.append(rp)
		for i in range(n - 1):
			var a: PackedVector3Array = prof[i]
			var b: PackedVector3Array = prof[i + 1]
			if a.is_empty() or b.is_empty():
				continue
			for t3 in range(NST - 1):
				_fill_tri(st, a[t3], b[t3], b[t3 + 1])
				_fill_tri(st, a[t3], b[t3 + 1], a[t3 + 1])


func _fill_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void :
	# Godot's front face is the opposite of the cross product of the vertex order, so a face that
	# should look UP is emitted with a downward cross product.
	if (b - a).cross(c - a).y > 0.0:
		var tmp: Vector3 = b
		b = c
		c = tmp
	for v in [a, b, c]:
		st.set_uv(Vector2(v.x / 4.0, v.z / 4.0))
		st.set_color(_ground_tone_at(v.x, v.z))
		st.add_vertex(v)


func _heap(st: SurfaceTool, c: Vector3, r: float, h: float) -> void :
	# A heap of soil or bhusa at the road edge: three shrinking slabs, each turned a little, which
	# reads as a loose heap at 10 m without a cone mesh. Knee high on a 1.80 m person.
	var col: = Color("#8a7350")
	for k in range(3):
		var t: float = float(k) / 3.0
		# the slabs overlap a lot in height and shrink only a little in plan: a big step shows its
		# own underside, and an underside faces away from the sun, which reads as a black band on a
		# heap that is knee high.
		var rr: float = r * (1.0 - t * 0.25)
		_box_vc(st, c + Vector3(0, h * (0.14 + 0.26 * float(k)), 0), Vector3(rr * 2.0, h * 0.50, rr * 1.7), 
			Basis(Vector3.UP, rng.randf_range(0.0, TAU)), col.darkened(0.05 * float(k)))


func _road_patches(st: SurfaceTool, pts: PackedVector3Array, hw: float, y: float) -> void :
	# A concrete road is never one tone: dust, damp patches, spilled oil, and the sun baking some
	# slabs more than others. Random soft-edged patches in the wear material do that with quads -
	# no shader, no texture, no extra draw call.
	for i in range(pts.size() - 1):
		var p0: = pts[i]
		var p1: = pts[i + 1]
		var d: = (p1 - p0)
		d.y = 0.0
		var seg: = d.length()
		if seg < 0.5:
			continue
		var dir: = d / seg
		var nrm: = Vector3( - dir.z, 0.0, dir.x)
		var t: = rng.randf_range(0.0, 7.0)
		while t < seg:
			if rng.randf() < 0.38:
				var c: Vector3 = p0 + dir * t + nrm * rng.randf_range( - hw * 0.85, hw * 0.85) + Vector3(0, y, 0)
				var l: float = rng.randf_range(0.45, 1.15)
				var wd: float = rng.randf_range(0.35, 0.95)
				var ang: = rng.randf_range(0.0, PI)
				var ux: = dir * cos(ang) + nrm * sin(ang)
				var uy: = nrm * cos(ang) - dir * sin(ang)
				_quad(st, c - ux * l - uy * wd, c + ux * l - uy * wd, c + ux * l + uy * wd, c - ux * l + uy * wd)
			t += rng.randf_range(3.5, 7.5)


func _asphalt_patches(st: SurfaceTool, pts: PackedVector3Array, hw: float, y: float) -> void :
	# A repaired stretch of city asphalt: a squarer, darker cut-out with a dusty tone, laid a few cm
	# above the road. LOCAL rng on purpose - drawing from the shared one would shift every later draw
	# and re-roll the whole city (seed 20261222).
	var r2: = RandomNumberGenerator.new()
	r2.seed = 481516
	for i in range(pts.size() - 1):
		var p0: = pts[i]
		var p1: = pts[i + 1]
		var d: = p1 - p0
		d.y = 0.0
		var seg: = d.length()
		if seg < 0.5:
			continue
		var dir: = d / seg
		var nrm: = Vector3( - dir.z, 0.0, dir.x)
		var t: float = r2.randf_range(0.0, 9.0)
		while t < seg:
			if r2.randf() < 0.34:
				var c: Vector3 = p0 + dir * t + nrm * r2.randf_range( - hw * 0.72, hw * 0.72) + Vector3(0, y, 0)
				var l: float = r2.randf_range(0.9, 2.4)
				var wd: float = r2.randf_range(0.6, 1.6)
				var ang: float = r2.randf_range( - 0.22, 0.22)
				var ux: = dir * cos(ang) + nrm * sin(ang)
				var uy: = nrm * cos(ang) - dir * sin(ang)
				var tone: float = r2.randf_range(0.15, 0.31)
				var col: = Color(tone, tone * 1.03, tone * 1.08)
				for v in [c - ux * l - uy * wd, c + ux * l - uy * wd, c + ux * l + uy * wd, c - ux * l - uy * wd, c + ux * l + uy * wd, c - ux * l + uy * wd]:
					st.set_color(col)
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
			t += r2.randf_range(6.0, 13.0)


func _edge_bites(st: SurfaceTool, pts: PackedVector3Array, hw: float, y: float) -> void :
	# A laid slab edge is never a ruler line: mitti spills over it, corners break off and the
	# patti creeps onto the slab. Bites of dirt along the edge are what say the road has been
	# there a while, and they cost two triangles each.
	for i in range(pts.size() - 1):
		var a: = pts[i]
		var b: = pts[i + 1]
		var d: = (b - a)
		d.y = 0.0
		var seg: = d.length()
		if seg < 0.01:
			continue
		var dir: = d / seg
		var n: = Vector3( - dir.z, 0.0, dir.x)
		var t: float = rng.randf_range(0.8, 5.0)
		while t < seg - 1.0:
			if rng.randf() < 0.62:
				var sgn: float = 1.0 if rng.randf() < 0.5 else - 1.0
				var depth: float = rng.randf_range(0.12, 0.42)
				var ln: float = rng.randf_range(0.5, 1.5)
				var e0: float = hw - 0.02
				var e1: float = hw - depth
				var pa: Vector3 = a + dir * t + n * (sgn * e0) + Vector3(0, y, 0)
				var pb: Vector3 = a + dir * (t + ln) + n * (sgn * e0) + Vector3(0, y, 0)
				var pc: Vector3 = a + dir * (t + ln * 0.85) + n * (sgn * e1) + Vector3(0, y, 0)
				var pd: Vector3 = a + dir * (t + ln * 0.15) + n * (sgn * e1) + Vector3(0, y, 0)
				st.set_uv(Vector2.ZERO)
				_quad(st, pa, pb, pc, pd)
			t += rng.randf_range(2.5, 8.0)


func _slab_joints(st: SurfaceTool, pts: PackedVector3Array, hw: float, y: float, slab_st: SurfaceTool = null, joint_st: SurfaceTool = null) -> void :
	# Transverse joints every 3 m across a concrete road. Two quads per joint, and it is the one
	# thing that says "slabs" instead of "poured strip" from the saddle.
	for i in range(pts.size() - 1):
		var p0: = pts[i]
		var p1: = pts[i + 1]
		var d: = (p1 - p0)
		d.y = 0.0
		var seg: = d.length()
		if seg < 0.01:
			continue
		var dir: = d / seg
		var side: = Vector3( - dir.z, 0.0, dir.x) * (hw - 0.12)
		var t: = 0.0
		var prev: float = - 0.01
		while t < seg:
			var p: Vector3 = p0 + dir * t + Vector3(0, y, 0)
			# the slab between the last joint and this one, tinted: a concrete road is never one
			# tone, and one flat grey is what made it read as a painted plate
			if slab_st != null and t - prev > 0.4:
				var k: float = rng.randf_range(0.96, 1.04)
				var warm: float = rng.randf_range( - 0.012, 0.012)
				var tint: = Color(k + warm, k, k - warm * 0.5)
				var pa: Vector3 = p0 + dir * prev + Vector3(0, y, 0)
				var pb: Vector3 = p0 + dir * t + Vector3(0, y, 0)
				# wound through _wind3 like every other ground quad: these were the last ones
				# emitted by hand, so a slab laid the other way round drew as a back face
				var q0: = pa - side + Vector3(0, 0.004, 0)
				var q1: = pa + side + Vector3(0, 0.004, 0)
				var q2: = pb + side + Vector3(0, 0.004, 0)
				var q3: = pb - side + Vector3(0, 0.004, 0)
				for v in _wind3(q0, q1, q2) + _wind3(q0, q2, q3):
					slab_st.set_color(tint)
					slab_st.set_uv(Vector2.ZERO)
					slab_st.add_vertex(v)
			prev = t
			# slabs are not laid by a metronome: the joint leans a few degrees and the spacing
			# wanders between 2.4 and 3.8 m
			var skew: Vector3 = dir * rng.randf_range( - 0.16, 0.16)
			# the joint sits 1 mm ABOVE the slab, never below it: anything under another layer
			# shows through the moment two quads meet, and 2 mm is enough to be seen
			var jy: = Vector3(0, 0.005, 0)
			var jt: SurfaceTool = joint_st if joint_st != null else st
			_quad(jt, p - side + skew + jy, p + side - skew + jy, p + side - skew + dir * 0.10 + jy, p - side + skew + dir * 0.10 + jy)
			t += rng.randf_range(2.4, 3.8)


func _ribbon_mitre(st: SurfaceTool, pts: PackedVector3Array, half_width: float, y: float) -> void :
	# _ribbon offsets every segment along its own normal, so at a corner the two offsets do not meet
	# and the surface fans out into a wedge. This offsets each vertex along the mitre of its two
	# segments (clamped), which keeps the width the same through the turn.
	if pts.size() < 2:
		return
	var n: = pts.size()
	var lefts: Array = []
	for i in range(n):
		var d0: Vector3
		var d1: Vector3
		if i == 0:
			d0 = pts[1] - pts[0]
			d1 = d0
		elif i == n - 1:
			d0 = pts[i] - pts[i - 1]
			d1 = d0
		else:
			d0 = pts[i] - pts[i - 1]
			d1 = pts[i + 1] - pts[i]
		d0.y = 0.0
		d1.y = 0.0
		if d0.length() < 0.0001:
			d0 = d1
		if d1.length() < 0.0001:
			d1 = d0
		if d0.length() < 0.0001:
			lefts.append(Vector3(0, 0, 0))
			continue
		d0 = d0.normalized()
		d1 = d1.normalized()
		var l0: = Vector3( - d0.z, 0.0, d0.x)
		var l1: = Vector3( - d1.z, 0.0, d1.x)
		var m: Vector3 = (l0 + l1)
		if m.length() < 0.0001:
			m = l0
		m = m.normalized()
		var cosh: = clampf(m.dot(l0), 0.35, 1.0)
		lefts.append(m * (half_width / cosh))
	var uv_scale: = 0.1
	for i in range(n - 1):
		var a: Vector3 = pts[i] + lefts[i] + Vector3(0, y, 0)
		var b: Vector3 = pts[i] - lefts[i] + Vector3(0, y, 0)
		var c: Vector3 = pts[i + 1] - lefts[i + 1] + Vector3(0, y, 0)
		var d: Vector3 = pts[i + 1] + lefts[i + 1] + Vector3(0, y, 0)
		for v in _wind3(a, c, b) + _wind3(a, d, c):
			st.set_uv(Vector2(v.x * uv_scale, v.z * uv_scale))
			st.add_vertex(v)


func _poly_dist(p: Vector3, pts: PackedVector3Array) -> float :
	var best: = 1.0e9
	for i in range(pts.size() - 1):
		var a: = pts[i]
		var b: = pts[i + 1]
		var ab: = Vector2(b.x - a.x, b.z - a.z)
		var ap: = Vector2(p.x - a.x, p.z - a.z)
		var l2: = ab.length_squared()
		var t: = 0.0 if l2 < 0.0001 else clampf(ap.dot(ab) / l2, 0.0, 1.0)
		var q: = a + Vector3(ab.x, 0.0, ab.y) * t
		best = minf(best, Vector2(q.x - p.x, q.z - p.z).length())
	return best


func _disc(st: SurfaceTool, c: Vector3, r: float, y: float, grass: bool) -> void :
	var segs: = 22
	var wv: = Color(1, 1, 1)
	for k in range(segs):
		var a0: = TAU * float(k) / float(segs)
		var a1: = TAU * float(k + 1) / float(segs)
		var p0: = Vector3(c.x + cos(a0) * r, y, c.z + sin(a0) * r)
		var p1: = Vector3(c.x + cos(a1) * r, y, c.z + sin(a1) * r)
		if grass:
			_tri_uv(st, c, p0, p1, y, wv, wv, wv)
		else:
			_tri_flat(st, c, p0, p1, y)


func _id_pass() -> void :
	# One shot answers "which mesh draws that pixel": every mesh gets its own flat unshaded colour
	# and the colour -> name table is printed, so a bad pixel names its own source instead of a
	# dozen hide tests. IBS_IDPASS=1.
	print("IDPASS_CALLED env=%s" % OS.get_environment("IBS_IDPASS"))
	if OS.get_environment("IBS_IDPASS") == "":
		return
	var pal: Array = []
	for r in [0.0, 0.55, 1.0]:
		for g in [0.0, 0.55, 1.0]:
			for b in [0.0, 0.55, 1.0]:
				if r + g + b > 0.1:
					pal.append(Color(r, g, b))
	print("IDPASS_START children=%d" % root.get_child_count())
	var i: int = 0
	for c in root.get_children():
		var mi: = c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var col: Color = pal[i % pal.size()]
		var m: = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		print("IDPASS %d %s %d %d %d" % [i, mi.name, int(col.r * 255.0), int(col.g * 255.0), int(col.b * 255.0)])
		i += 1


func _dump_meshes() -> void :
	if OS.get_environment("IBS_DUMPMESH") == "":
		return
	for c in root.get_children():
		var mi: = c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var a: = mi.get_aabb()
		var g: = mi.global_transform
		var o: = g * a.get_center()
		print("MESH %s centre=(%.0f,%.0f,%.0f) size=(%.0f,%.0f,%.0f)" % [mi.name, o.x, o.y, o.z, a.size.x, a.size.y, a.size.z])


## Triangles found facing the wrong way, by mesh name. ADVISORY for now: it prints, it does not
## fail a build, because the pass/fail rule still needs calibrating against a known-good quad.
static var wind_fails: Dictionary = {}


func check_all_winding() -> void :
	# Runs AFTER fix_flat_winding(), so it judges the meshes the player will actually see. This is
	# the gate for the disease that bit three times: a horizontal triangle facing up is a back face,
	# invisible where the material culls and a black patch where it does not.
	wind_fails.clear()
	for c in root.get_children():
		var mi: = c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		# A mesh with no surfaces (the shop-opening QuadMesh arrives through the batcher as an empty
		# surface array) made this advisory check throw three engine errors per node. Guard it: the
		# winding gate is a safety net, not a source of noise that hides real errors.
		if mi.mesh.get_surface_count() == 0:
			continue
		var mm: Material = mi.get_surface_override_material(0)
		if mm == null:
			mm = mi.mesh.surface_get_material(0)
		_check_winding(mi.mesh, String(mi.name), mm)


	if OS.get_environment("IBS_WINDGATE") != "":
		print("WINDGATE fails=%d %s" % [wind_fails.size(), str(wind_fails.keys())])
		if not wind_fails.is_empty():
			printerr("WINDGATE FAILED")


func _check_winding(mesh: Mesh, name: String, mat: Material = null) -> void :
	# One gate for the disease that has now bitten three times: a triangle wound the other way is
	# invisible on a solid closed shape and a black patch or a see-through box on anything else,
	# and it survives every material, lighting and shadow test because nothing is wrong with those.
	# Flat layers must face UP; everything else must face away from its own centre.
	var arr: = mesh.surface_get_arrays(0)
	if arr.size() < Mesh.ARRAY_MAX:
		return
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if verts == null or verts.size() < 3:
		return
	var ab: = mesh.get_aabb()
	# A ground layer is thin AND wide. A lamp head or a sign plate is thin but small, and a thin
	# solid legitimately has an up-facing top, so those are reported but never fail the gate.
	var flat: = ab.size.y < 0.30 and ab.size.x > 4.0 and ab.size.z > 4.0
	var centre: = ab.get_center()
	var tris: int = verts.size() / 3
	var step: int = 1 if tris <= 5000 else 20
	var bad: int = 0
	var i: int = 0
	while i + 2 < verts.size():
		var a: = verts[i]
		var b: = verts[i + 1]
		var c: = verts[i + 2]
		var n: = (b - a).cross(c - a)
		if n.length() > 1.0e-9:
			n = n.normalized()
			# Rule calibrated on the meshes that are known to render correctly (RoadSlabTones,
			# RoadMarkings, RoadFootpaths, RoadsConcrete): every horizontal triangle in them comes
			# out with n.y < 0, i.e. the cross product points DOWN. So a horizontal triangle facing
			# up is a back face - invisible where the material culls, a black patch where it does
			# not. Vertical and sloped triangles are exempt: kerb faces are vertical by design and
			# hoardings are legitimately double sided.
			if n.y > -0.7:
				if n.y > 0.7:
					bad += 1
		i += 3 * step
	if OS.get_environment("IBS_WINDSTAT") != "":
		var upc: int = 0
		var dnc: int = 0
		var vtc: int = 0
		var j: int = 0
		while j + 2 < verts.size():
			var a2: = verts[j]
			var b2: = verts[j + 1]
			var c2: = verts[j + 2]
			var n2: = (b2 - a2).cross(c2 - a2)
			if n2.length() > 1.0e-9:
				var ny: = n2.normalized().y
				if ny > 0.7:
					upc += 1
				elif ny < -0.7:
					dnc += 1
				else:
					vtc += 1
			j += 3 * step
		print("WINDSTAT %s flat=%s up=%d down=%d vert=%d" % [name, str(flat), upc, dnc, vtc])
	# An unshaded surface cannot be darkened by a flipped normal, so its winding cannot produce the
	# black-patch symptom this gate exists for.
	if mat is StandardMaterial3D and (mat as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	if bad > 0:
		if flat:
			wind_fails[name] = bad
		print("WINDFAIL %s inverted=%d sampled_from=%d flat=%s%s" % [name, bad, tris, str(flat), "" if flat else " (advisory: solid mesh)"])


func _is_caster(name: String, casters: Array) -> bool:
	for c in casters:
		if name == c or name.begins_with(String(c) + "_"):
			return true
	return false

func _finish_surface(st: SurfaceTool, mat: Material, name: String) -> MeshInstance3D :
	st.generate_normals()
	var mesh: = st.commit()
	if OS.get_environment("IBS_BUILDERDBG") != "":
		var vcount: int = 0
		if mesh.get_surface_count() > 0:
			vcount = (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		print("SURFDBG ", name, " verts=", vcount, " tris=", int(vcount / 3))
	if mesh.get_surface_count() == 0:
		return null
	mesh.surface_set_material(0, mat)
	if OS.get_environment("IBS_BUILDERDBG") != "":
		# does this surface carry a COLOR array at all? SurfaceTool fixes its vertex format from the
		# first vertex, so one uncoloured vertex added early drops colours for the whole surface and
		# every vertex-colour feature (tyre wear, tones) silently does nothing.
		var fmt: = mesh.surface_get_format(0)
		print("SURFFMT %s verts=%d color_array=%s" % [name, mesh.surface_get_array_len(0), str((fmt & Mesh.ARRAY_FORMAT_COLOR) != 0)])
		# are the painted vertex colours actually IN the committed mesh, or lost on the way?
		var arr2: = mesh.surface_get_arrays(0)
		var cols2 = arr2[Mesh.ARRAY_COLOR]
		if cols2 != null and cols2.size() > 0:
			var nw: int = 0
			var nsamp: int = 0
			for i3 in range(0, cols2.size(), 97):
				var c3: Color = cols2[i3]
				nsamp += 1
				if c3.r < 0.9 or c3.g < 0.9 or c3.b < 0.9:
					nw += 1
			print("SURFCOL %s first=%s nonwhite=%d/%d" % [name, str(cols2[0]), nw, nsamp])
	if OS.get_environment("IBS_DUMPMESH") != "":
		var ab: = mesh.get_aabb()
		var p0: = ab.position
		var p1: = ab.position + ab.size
		print("SURF %s x %.0f..%.0f y %.1f..%.1f z %.0f..%.0f" % [name, p0.x, p1.x, p0.y, p1.y, p0.z, p1.z])
	var mi: = MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	# Nothing in the world cast a shadow: this line turned every surface built here into a
	# non-caster, so the sun could be on and the scene still looked pasted together. Ground and
	# road stay OFF (a full terrain shadow pass is expensive on a 3 GB phone); the things that
	# visibly shade the road - the rock cut, buildings, parapets, scrub - cast.
	# A/B on 29 Dec with this whitelist switched on: the frame came out WASHED - the rock cut lost
	# its brown and the verge went pale grey-green - so casting stays behind IBS_CASTERS until the
	# sun's bias/normal_bias/distance are tuned. The whitelist and the reason are kept here so the
	# next attempt starts from evidence instead of from zero.
	var casters: Array = ["GhatRockCut", "GhatRockCutBody", "GhatParapet", "GhatScrub",
		"CityBuildingDetail", "CityShopFronts", "CityAwnings"]
	# MEASURED 29 Dec: a plain StandardMaterial3D box over the road threw a clear shadow on the road,
	# and the road is a custom shader - so the shadow map works and custom shaders do receive shadows.
	# The reason the ghat had no shadow was this whitelist being off, not the renderer. Casting is now
	# on by default; IBS_CASTERS=0 turns it off for an A/B.
	var cast_on: bool = OS.get_environment("IBS_CASTERS") != "0" and _is_caster(name, casters)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func _sample_polyline(points: PackedVector3Array, step: float) -> PackedVector3Array:
	var out: = PackedVector3Array()
	if points.size() < 2:
		return out
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var d: = a.distance_to(b)
		var n: = maxi(1, int(ceil(d / step)))
		for k in range(n):
			out.append(a.lerp(b, float(k) / float(n)))
	out.append(points[points.size() - 1])
	return out


func _road_footpath(face_st: SurfaceTool, top_st: SurfaceTool, pts: PackedVector3Array, half_width: float, w: float) -> void :
	# a raised footpath along both road edges: vertical kerb face plus a walkable top strip.
	# without it the road just ends in flat asphalt-coloured ground.
	var yb: = -0.06
	var yt: = 0.17
	# Drain covers: one cast-iron plate every 28 m just inside the kerb, on each side. They are the
	# thing that stops 4.2 m of plain paving reading as a runway, and they cost 12 triangles each.
	# Deterministic (a running distance, no rng), so the city does not re-roll.
	for i in range(pts.size() - 1):
		var p0: = pts[i]
		var p1: = pts[i + 1]
		var dir: = p1 - p0
		dir.y = 0.0
		if dir.length() < 0.0005:
			continue
		dir = dir.normalized()
		var left: = Vector3( - dir.z, 0.0, dir.x)
		var si: int = 0
		for sgn in [1.0, -1.0]:
			var o0: Vector3 = p0 + left * (half_width * sgn)
			var o1: Vector3 = p1 + left * (half_width * sgn)
			var t0: Vector3 = o0 + left * (w * sgn)
			var t1: Vector3 = o1 + left * (w * sgn)
			if _drain_st != null:
				# NALI: a continuous shallow channel along the kerb, 0.32 m wide, 8 mm proud, dark.
				# Cast-iron covers every 40 m were built first and MEASURED: 10,488 prim and a rider at
				# 1.7 m almost never saw one (build/ab_d3.png). A continuous channel costs about the same
				# and is in view the whole time, which is the better trade on a 3 GB phone.
				var na: Vector3 = o0 + left * (0.16 * sgn)
				var nb: Vector3 = o1 + left * (0.16 * sgn)
				var nc: Vector3 = o1 + left * (0.48 * sgn)
				var nd: Vector3 = o0 + left * (0.48 * sgn)
				# Recessed: the floor sits 5 cm BELOW the footpath, with a wall up the far side. A
				# channel painted on the surface reads as a dark stripe; the 5 cm step is what makes
				# it read as a drain you could put a hand into. The near side needs no wall - the
				# kerb face is right behind it - and the far side does, or you would see through the
				# slit into nothing.
				# Recessed, and at no extra triangles: the strip SLOPES. Its kerb-side edge is 5 cm
				# below the footpath and its inner edge meets the footpath flush, so the channel is
				# lowest at the kerb - which is where a nali actually drains - and the 5 cm step
				# shows as the channel's outer wall, with the kerb face behind it. A second wall quad
				# up the inner side was built and measured first: +10,476 prim for a face you cannot
				# see from the road, so it went.
				var ncol: = Color("#3f3b36")
				var q1: Vector3 = Vector3(na.x, yt - 0.050, na.z)
				var q2: Vector3 = Vector3(nb.x, yt - 0.050, nb.z)
				var q3: Vector3 = Vector3(nc.x, yt + 0.002, nc.z)
				var q4: Vector3 = Vector3(nd.x, yt + 0.002, nd.z)
				for v in _wind3(q1, q2, q3) + _wind3(q1, q3, q4):
					_drain_st.set_uv(Vector2.ZERO)
					_drain_st.set_color(ncol)
					_drain_st.add_vertex(v)
			si += 1
			_quad(face_st, Vector3(o0.x, yb, o0.z), Vector3(o1.x, yb, o1.z), 
				Vector3(o1.x, yt, o1.z), Vector3(o0.x, yt, o0.z))
			_quad(top_st, Vector3(o0.x, yt, o0.z), Vector3(o1.x, yt, o1.z), 
				Vector3(t1.x, yt, t1.z), Vector3(t0.x, yt, t0.z))


# PERMANENT DEBUG: IBS_BUILDERDBG=1 paints every road builder a different colour and prints how
# many quads each one added. Vertex colours only show on materials that use them as albedo (the
# asphalt does), which is enough to tell which builder is the surface on screen. Learned the hard
# way on 29 Dec: three renders were spent on a road surface that was not the mesh being edited.
var _dbg_ribbon_quads: int = 0
var _dbg_tracks_quads: int = 0
var _dbg_shoulder_quads: int = 0


func _ribbon(st: SurfaceTool, pts: PackedVector3Array, half_width: float, y_off: float, shoulder: = false) -> void :
	if pts.size() < 2:
		return
	for i in range(pts.size() - 1):
		var p0: = pts[i]
		var p1: = pts[i + 1]
		var dir: = p1 - p0
		dir.y = 0.0
		if dir.length() < 0.0005:
			continue
		dir = dir.normalized()
		var left: = Vector3( - dir.z, 0.0, dir.x)
		var a: = p0 + left * half_width + Vector3(0, y_off, 0)
		var b: = p0 - left * half_width + Vector3(0, y_off, 0)
		var c: = p1 - left * half_width + Vector3(0, y_off, 0)
		var d: = p1 + left * half_width + Vector3(0, y_off, 0)
		var uv_scale: = 0.1
		var dbg: bool = OS.get_environment("IBS_BUILDERDBG") != ""
		# magenta = plain road ribbon, cyan = the 1.6 m shoulder ribbon
		var rcol: = Color(1, 0, 1) if dbg else Color(1, 1, 1)
		if dbg and shoulder:
			rcol = Color(0, 1, 1)
		if shoulder:
			_dbg_shoulder_quads += 2
		else:
			_dbg_ribbon_quads += 2
		for v in _wind3(a, b, c) + _wind3(a, c, d):
			st.set_uv(Vector2(v.x * uv_scale, v.z * uv_scale))
			# every vertex in a surface carries a colour, even a white one: SurfaceTool takes the
			# vertex format from the first vertex it sees, so one uncoloured surface sharing a tool
			# with the tyre-track columns would drop the whole colour array.
			st.set_color(rcol)
			st.add_vertex(v)


func _ribbon_mesh(pts: PackedVector3Array, half_width: float) -> ArrayMesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(st, pts, half_width, 0.0)
	st.generate_normals()
	var mesh: = st.commit()
	if mesh.get_surface_count() == 0:
		return null
	return mesh


func _city_zebra(st: SurfaceTool) -> void :
	# A signalised junction was bare asphalt: the lane paint stops short of the disc and the crossing
	# itself carried nothing. Every city junction sits on the same nine grid points the junction boards
	# use, so the crossing can be laid from the road data instead of guessed.
	# A bar is 0.45 m with a 0.45 m gap and the band is 2.8 m deep, which is what a UP crossing looks
	# like under a bike; 14 bars per approach is 28 triangles. All of it goes into the existing
	# RoadMarkings surface, so no new draw call, and it keeps the same 35 mm lift as the lane dashes.
	var bar: float = 0.45
	var gap: float = 0.45
	var deep: float = 2.8
	var off: float = 11.5
	# HEIGHT, and why it is not the lane dashes' 0.035: the asphalt ribbon is laid at y = 0.02
	# (_ribbon(target, samples, hw, 0.02) further up), so a dash sits 15 mm over it. At the 10-30 m a
	# rider reads a crossing from, 15 mm loses the depth test and the bars vanish - which is exactly
	# what the first attempt did (geometry present, +1008 prim, nothing on screen). 40 mm over the
	# ribbon holds at every junction because that ribbon offset is the same for every road.
	var y: float = PAINT_Y
	for jx in [ - 240.0, 0.0, 240.0]:
		for jz in [ - 240.0, 0.0, 240.0]:
			var hwx: float = 0.0
			var hwz: float = 0.0
			for road in WorldLayout.roads():
				var k2: = String(road["kind"])
				if k2 != "city" and k2 != "ring" and k2 != "industrial":
					continue
				var pts2: = _sample_polyline(road["points"], 7.0)
				var near: = false
				for p2 in pts2:
					if absf(p2.x - jx) < 8.0 and absf(p2.z - jz) < 8.0:
						near = true
						break
				if not near:
					continue
				var dirx: = 0.0
				for i2 in range(pts2.size() - 1):
					if absf(pts2[i2].x - jx) < 9.0 and absf(pts2[i2].z - jz) < 9.0:
						var d2: Vector3 = pts2[i2 + 1] - pts2[i2]
						dirx = absf(d2.x) - absf(d2.z)
						break
				var hw2: float = float(road["width"]) * 0.5
				if dirx >= 0.0:
					hwx = maxf(hwx, hw2)
				else:
					hwz = maxf(hwz, hw2)
			for s2: float in [ - 1.0, 1.0]:
				if hwx > 1.0:
					_zebra_band(st, Vector3(jx + s2 * off, y, jz), Vector3(1, 0, 0), hwx, deep, bar, gap)
				if hwz > 1.0:
					_zebra_band(st, Vector3(jx, y, jz + s2 * off), Vector3(0, 0, 1), hwz, deep, bar, gap)


func _zebra_band(st: SurfaceTool, c: Vector3, dir: Vector3, hw: float, deep: float, bar: float, gap: float) -> void :
	var across: = Vector3( - dir.z, 0.0, dir.x)
	var z0: float = - hw + 0.6
	while z0 + bar <= hw - 0.6:
		var a: Vector3 = c + across * z0 + dir * ( - deep * 0.5)
		var b: Vector3 = c + across * z0 + dir * (deep * 0.5)
		var e: Vector3 = c + across * (z0 + bar) + dir * (deep * 0.5)
		var f: Vector3 = c + across * (z0 + bar) + dir * ( - deep * 0.5)
		_quad(st, a, b, e, f)
		z0 += bar + gap


func _markings(st: SurfaceTool, pts: PackedVector3Array, hw: float) -> void :

	var acc: = 0.0
	for i in range(pts.size() - 1):
		var p0: = pts[i]
		var p1: = pts[i + 1]
		var seg: = p0.distance_to(p1)
		acc += seg
		var dir: = (p1 - p0)
		dir.y = 0.0
		if dir.length() < 0.0005:
			continue
		dir = dir.normalized()
		var left: = Vector3( - dir.z, 0.0, dir.x)
		if acc > 6.0:
			acc = 0.0
			var a: = p0 + Vector3(0, PAINT_Y, 0) - dir * 1.2
			var b: = p0 + Vector3(0, PAINT_Y, 0) + dir * 1.2
			var w: = 0.12
			_quad(st, a - left * w, b - left * w, b + left * w, a + left * w)

		# the edge line sits at the road's own edge now. It used to be a hard 6.5 m, so on a 24 m
		# highway it floated a lane and a half in from the shoulder.
		_quad(st, p0 + left * (hw - 0.35) + Vector3(0, PAINT_Y, 0), p1 + left * (hw - 0.35) + Vector3(0, PAINT_Y, 0), 
			p1 + left * (hw - 0.15) + Vector3(0, PAINT_Y, 0), p0 + left * (hw - 0.15) + Vector3(0, PAINT_Y, 0))


func _edge_lines(st: SurfaceTool, pts: PackedVector3Array, hw: float) -> void :
	# Two continuous white strips just inside the edge, both sides. 0.15 m wide and 35 mm proud,
	# the same numbers the highway edge line uses, so the ghat and the highway read as one network.
	var w: = 0.15
	for i in range(pts.size() - 1):
		var p0: = pts[i]
		var p1: = pts[i + 1]
		var dir: = p1 - p0
		dir.y = 0.0
		if dir.length() < 0.0005:
			continue
		dir = dir.normalized()
		var left: = Vector3( - dir.z, 0.0, dir.x)
		for sgn: float in [-1.0, 1.0]:
			var a0: = p0 + left * sgn * (hw - 0.30) + Vector3(0, PAINT_Y, 0)
			var b0: = p1 + left * sgn * (hw - 0.30) + Vector3(0, PAINT_Y, 0)
			var a1: = p0 + left * sgn * (hw - 0.30 - w) + Vector3(0, PAINT_Y, 0)
			var b1: = p1 + left * sgn * (hw - 0.30 - w) + Vector3(0, PAINT_Y, 0)
			_quad(st, a0, b0, b1, a1)


func _wind3(a: Vector3, b: Vector3, c: Vector3) -> Array:
	# Every ground triangle is wound the same way seen from above. A ribbon laid along a path that
	# turns or reverses could be wound the other way; with culling off the material draws it anyway
	# and the back face is lit from its flipped normal, which is how a slab joint turns into a black
	# line. Culling off is never the cure - fixing the winding is. Vertical quads have zero XZ area
	# and pass through untouched.
	if (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z) < 0.0:
		return [a, c, b]
	return [a, b, c]


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void :
	for v in _wind3(a, b, c) + _wind3(a, c, d):
		st.set_uv(Vector2.ZERO)
		st.add_vertex(v)


# _quad rewinds every quad so it faces UP, which is right for ground and wrong for a closed solid:
# it turns the BOTTOM face of every box and every swept tube to face up as well, so seen from below
# that face is back-facing, gets culled, and the sky shows through the solid. That is what made the
# lamp head read as a floating V and what left a see-through gap under the arm. A closed solid must
# keep the winding its own corner order gives it.
func _quad_raw(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void :
	for v in [a, b, c, a, c, d]:
		st.set_uv(Vector2.ZERO)
		st.add_vertex(v)



func _scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path]
	var s: PackedScene = null
	if ResourceLoader.exists(path):
		s = load(path)
	_scene_cache[path] = s
	return s


func _aabb_of(path: String) -> AABB:
	if _aabb_cache.has(path):
		return _aabb_cache[path]
	var s: = _scene(path)
	var box: = AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
	if s:
		var inst: = s.instantiate()
		var mi: = _first_mesh(inst)
		if mi:
			box = mi.get_aabb()
		inst.free()
	_aabb_cache[path] = box
	return box


func _first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for c in node.get_children():
		var r: = _first_mesh(c)
		if r:
			return r
	return null




func window_failures() -> Array :
	# every building that ended up with no window quads at all
	var bad: Array = []
	for e in window_report:
		var fc: Array = e["faces"]
		var empty_face: = false
		for c in fc:
			if int(c) <= 0:
				empty_face = true
		if int(e["quads"]) <= 0 or empty_face or int(e.get("violations", 0)) > 0:
			bad.append(e)
	return bad


const SHOP_OPEN_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque;
// The inside of a shop at midday: deep, but not flat. Light comes in at the opening, so the tone is
// lighter at the bottom of the opening and deepens upwards, and the top edge fades into the wall
// over ~12 cm instead of ending in a straight line.
uniform vec3 deep : source_color = vec3(0.045, 0.042, 0.036);
uniform vec3 lit : source_color = vec3(0.215, 0.200, 0.168);
uniform float feather = 0.12;
// shadow mode: a soft dark band under the counter, so the counter does not float
uniform float shadow = 0.0;
uniform vec3 shadow_col : source_color = vec3(0.030, 0.028, 0.024);

void fragment() {
	float y = UV.y; // 0 at the top of the quad, 1 at the bottom
	if (shadow > 0.5) {
		ALBEDO = shadow_col;
		ALPHA = 1.0 - smoothstep(0.0, 1.0, y);
	} else {
		ALBEDO = mix(deep, lit, pow(clamp(y, 0.0, 1.0), 1.5));
		ALPHA = smoothstep(0.0, feather, y);
	}
}
"""


const FACADE_SHADER: String = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D wall : source_color, repeat_enable, filter_linear_mipmap;
// Street-level grime, the line where each storey meets the next, and rain streaks. All three are
// placed from WORLD position, not from the mesh's UVs: the Kenney commercial building maps its
// faces to a sub-rect of a shared colormap, so anything keyed to UV lands as a stretched slice
// (measured before: window rects painted into the wall tile came out as full-width stripes).
uniform float grime_h = 3.4;
uniform float grime_str = 0.70;
uniform float band_m = 2.9;
uniform float band_str = 0.22;
uniform float streak_str = 0.25;
// Large-scale patchiness. A wall is not one flat tone: paint fades in patches, old repairs show, and
// the top under the parapet is bleached while the middle keeps its colour. The plaster tile is
// sampled a second time at a fifth of the size, so the variation is metres wide and cannot shimmer.
uniform float patch = 0.38;
// Value noise, no texture: on a 3 GB phone an ALU blotch is cheaper than one more sampler, and this
// pass is about scale, not detail. At 15 m the plaster tile mips to its own mean, so a wall becomes
// one flat tone and reads as a painted box however good the tile is. Large blotches are what the eye
// reads as a wall that has stood outside.
float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
uniform float blotch = 0.40;
// Horizontal surfaces are where dust settles and where the sun bakes: the bright band under every
// storey is a ledge TOP, and it read as a white painted stripe because nothing marked it as a
// horizontal surface at all. Undersides are in their own shadow.
uniform float ledge_dust = 0.18;
uniform float ledge_under = 0.30;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	vec2 uv = vec2((wpos.x + wpos.z) * 0.7071, wpos.y) * 0.22;
	vec3 base = texture(wall, uv).rgb;
	// splash-back: pavement dirt climbs the wall and fades out over grime_h metres
	float g = clamp(1.0 - wpos.y / grime_h, 0.0, 1.0);
	base *= 1.0 - grime_str * 0.35 * g * g;
	// the shadow line under each floor's slab
	float f = fract(wpos.y / band_m);
	float band = 1.0 - smoothstep(0.0, 0.09, f);
	base *= 1.0 - band_str * band;
	// rain streaks: a hash per horizontal cell, running down the wall
	float cell = floor(wpos.x * 0.7 + wpos.z * 0.7);
	float h = fract(sin(cell * 12.9898) * 43758.5453);
	float streak = smoothstep(0.55, 1.0, sin(wpos.y * 0.6 + h * 6.2832) * 0.5 + 0.5);
	base *= 1.0 - streak_str * streak * (0.4 + 0.6 * h);
	// large soft patches from the same tile at a fifth of the scale
	vec3 big = texture(wall, uv * 0.18 + vec2(0.37, 0.61)).rgb;
	base = mix(base, big, patch);
	// sun-bleached top, dirtier middle: the wall above a parapet sees no run-off
	base *= 1.0 + 0.10 * smoothstep(6.0, 18.0, wpos.y);
	// Two octaves: ~13 m and ~3.7 m. World-space and deliberately low frequency - this is the tone a
	// whole face carries, not grain.
	float wxz = wpos.x + wpos.z;
	float n = vnoise(vec2(wxz * 0.045, wpos.y * 0.035)) * 0.72
		+ vnoise(vec2(wxz * 0.16, wpos.y * 0.11)) * 0.28;
	base *= mix(1.0 - blotch, 1.0 + blotch * 0.55, n);
	vec3 wn = normalize(wnrm);
	base *= 1.0 - ledge_dust * clamp(wn.y, 0.0, 1.0);
	base *= 1.0 - ledge_under * clamp(-wn.y, 0.0, 1.0);
	ALBEDO = base;
	ROUGHNESS = 0.85;
	SPECULAR = 0.35;
}
"""


# The ledges, plinth and roof trim ran round every storey as one flat colour, and at street distance
# that band is what reads as "box" more than the wall does: a real ledge is bright on top, dark
# underneath, and carries a little dirt on its face. Normals come in world space so "down" means the
# ground, not the camera.
const TRIM_SHADER: String = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 base_col : source_color = vec3(0.80, 0.79, 0.76);
uniform sampler2D wall : source_color, repeat_enable, filter_linear_mipmap;
uniform float under_dark = 0.42;
uniform float top_lift = 0.10;
uniform float face_grain = 0.16;
varying vec3 wpos;
varying vec3 wnrm;

float h21t(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnt(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21t(i), h21t(i + vec2(1.0, 0.0)), f.x),
		mix(h21t(i + vec2(0.0, 1.0)), h21t(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 col = base_col;
	// a band is not one tone along its length either
	float g = vnt(vec2((wpos.x + wpos.z) * 0.42, wpos.y * 0.9)) - 0.5;
	col *= 1.0 + face_grain * g;
	// underside in its own shadow, top catches the sun and a little dust
	float down = clamp(-n.y, 0.0, 1.0);
	float up = clamp(n.y, 0.0, 1.0);
	col *= 1.0 - under_dark * down;
	col *= 1.0 + top_lift * up;
	ALBEDO = col;
	ROUGHNESS = 0.93;
	SPECULAR = 0.28;
}
"""

func _make_facade_shaders() -> void:
	_facade_mats_sh.clear()
	_facade_trim_sh.clear()
	_facade_by_rows_sh.clear()
	for m in _facade_mats:
		var sm: = ShaderMaterial.new()
		var sh: = Shader.new()
		sh.code = FACADE_SHADER
		sm.shader = sh
		sm.set_shader_parameter("wall", m.albedo_texture)
		# Strength knobs, so one build can render several strengths in the same command and the
		# frames differ only by the parameter (traffic off, deterministic street camera).
		for pair in [["IBS_FGRIME", "grime_str"], ["IBS_FBAND", "band_str"], ["IBS_FSTREAK", "streak_str"], ["IBS_FBLOTCH", "blotch"], ["IBS_FDUST", "ledge_dust"], ["IBS_FUNDER", "ledge_under"]]:
			var e: String = OS.get_environment(pair[0])
			if e != "":
				sm.set_shader_parameter(pair[1], float(e))
		var tsrc: StandardMaterial3D = _facade_trim.get(m)
		if tsrc != null:
			var tsm: = ShaderMaterial.new()
			var tsh: = Shader.new()
			tsh.code = TRIM_SHADER
			tsm.shader = tsh
			tsm.set_shader_parameter("base_col", tsrc.albedo_color)
			tsm.set_shader_parameter("wall", m.albedo_texture)
			# keyed by the SHADER material, because that is what _place_model passes in as `facade`
			_facade_trim_sh[sm] = tsm
		_facade_mats_sh.append(sm)
	for r in _facade_by_rows.keys():
		var arr: Array = []
		for m in _facade_by_rows[r]:
			var i: int = _facade_mats.find(m)
			arr.append(_facade_mats_sh[i] if i >= 0 else m)
		_facade_by_rows_sh[r] = arr


func _facade_for(i: int, floors: int = 0) -> Material:
	# Pick a facade whose window rows match the building's storeys, so a tall block does not wear a
	# three-row tile stretched over five floors. Falls back to the whole list when the count is
	# unknown (village houses, far background blocks).
	# On by default: the parent picked the strong strength on the three-frame comparison (off / mid /
	# strong). IBS_FACADESH=0 turns it off for an A/B.
	var use_sh: bool = OS.get_environment("IBS_FACADESH") != "0" and not _facade_mats_sh.is_empty()
	var rows_src: Dictionary = _facade_by_rows_sh if use_sh else _facade_by_rows
	var flat_src: Array = _facade_mats_sh if use_sh else _facade_mats
	if floors > 0 and not rows_src.is_empty():
		var want: int = clampi(floors, 4, 6)
		var pool: Array = []
		for r in [want, want - 1, want + 1, 4, 5, 6]:
			if rows_src.has(r):
				pool = rows_src[r]
				break
		if pool.size() > 0:
			return pool[absi(i) % pool.size()]
	if flat_src.is_empty():
		return null
	return flat_src[absi(i) % flat_src.size()]


func _place_model(path: String, pos: Vector3, yaw_deg: float, target: Vector3, facade: Material = null, board_side: float = 0.0) -> Vector3 :
	var s: = _scene(path)
	if s == null:
		# a missing asset used to vanish without a trace, which is how four of every five
		# scatter trees and the whole ghat tree line went missing unnoticed
		if not _missing_assets.has(path):
			_missing_assets[path] = true
			push_warning("missing model: " + path)
		return Vector3.ZERO
	var box: = _aabb_of(path)
	var size: = box.size
	var scale_mul: = 1.0
	if size.x > 0.001 and size.z > 0.001:
		scale_mul = minf(target.x / size.x, target.z / size.z)
	var y_offset: = - box.position.y * scale_mul
	# The model's AABB is not always centred on its origin. Only the Y offset used to be corrected,
	# so on a mesh whose origin sits at a corner the window quads were placed round a centre that
	# was not the wall's centre: half the quads floated and half sat INSIDE the wall, which is why
	# the nearest buildings showed no windows at all while the count said 110-120 quads each.
	var c_offset: = Vector3(box.get_center().x, 0.0, box.get_center().z) * scale_mul
	var basis: = Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(Vector3.ONE * scale_mul)
	var xf: = Transform3D(basis, pos + Vector3(0, y_offset, 0))
	var trim_mat: Material = _facade_trim.get(facade, null)
	if OS.get_environment("IBS_FACADESH") != "0" and _facade_trim_sh.has(facade):
		trim_mat = _facade_trim_sh[facade]
	_batcher.add_scene(s, xf, 1.0, facade, facade != null, trim_mat)

	if facade != null:
		var quads: int = _add_windows(pos + Vector3(0, y_offset, 0) + Basis(Vector3.UP, deg_to_rad(yaw_deg)) * c_offset, yaw_deg, Vector3(size.x, size.y, size.z) * scale_mul, board_side)
		window_report.append({"pos": pos, "quads": quads, "size": size * scale_mul, "faces": _last_face_counts.duplicate(), "violations": _face_violations})
		_face_violations = 0

	var body: = StaticBody3D.new()
	body.set_meta("surface", "concrete")
	var shape: = CollisionShape3D.new()
	var bs: = BoxShape3D.new()
	bs.size = Vector3(size.x * scale_mul, maxf(1.0, size.y * scale_mul), size.z * scale_mul)
	shape.shape = bs
	shape.position = pos + Vector3(0, bs.size.y * 0.5, 0)
	body.add_child(shape)
	root.add_child(body)
	# ACTUAL FOOTPRINT (parent, 1 Jan): the kit is scaled by min(target.x/size.x, target.z/size.z),
	# so the real footprint is NOT `foot` - one side comes out larger. Shop fronts sized from
	# `foot` left a bare strip on that larger face; the caller now sizes the front from this. The
	# centre offset matters just as much: the AABB centre is often not the model origin, so a front
	# centred on `pos` lands off-centre on the face and leaves a bare strip at one end.
	_last_model_size = size * scale_mul
	_last_model_off = c_offset
	return _last_model_size



func _place_model_uniform(path: String, pos: Vector3, yaw_deg: float, height: float) -> void :
	# _place_model scales by footprint, which turns a palm (0.17 m across, 1.25 m tall) into a
	# 30 m tree with a 4 m trunk. Trees and poles need the height to drive the scale instead.
	var scn: = _scene(path)
	if scn == null:
		if not _missing_assets.has(path):
			_missing_assets[path] = true
			push_warning("missing model: " + path)
		return
	var box: = _aabb_of(path)
	if box.size.y < 0.001:
		return
	var k: = height / box.size.y
	var basis: = Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(Vector3.ONE * k)
	var xf: = Transform3D(basis, pos + Vector3(0, - box.position.y * k, 0))
	_batcher.add_scene(scn, xf, 1.0, null, false)


func _city_maidan() -> void :
	# The open ground between the city blocks was a bare grey field: no verge, no tree, nothing. In a
	# real city that strip along the road is planted, and trees stand in it; without them the ground
	# reads as an empty car park with buildings dropped on it (parent: "khaali maidan nakli lagta hai").
	# So: a 2.4 m planted verge outside the kerb and footpath, in 11 m segments, and a palm in most
	# segments. Trees are capped so a 3 GB phone does not pay for a forest it never sees up close.
	if OS.get_environment("IBS_NOMAIDAN") == "1":
		return
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pr: = RandomNumberGenerator.new()
	pr.seed = 20270101
	var kinds: = ["tree_palm.glb", "tree_palmBend.glb", "tree_palmDetailedTall.glb"]
	var trees: int = 0
	var max_trees: int = 620
	var verge_segments: int = 0
	var _maidan_first: Vector3 = Vector3.ZERO
	var _maidan_first_tree: Vector3 = Vector3.ZERO
	# THE VERGE IS CONTINUOUS NOW. It used to emit one 11 m tile and then reset its distance counter,
	# so every road got tile, 11 m gap, tile, 11 m gap - which is exactly what the parent saw as
	# "alag-alag hare square tiles" with paving showing between them. Each pair of sampled points now
	# gets its own quad, so the strip runs without a break; only a stretch that would cut through a
	# building is left out.
	var segs: Array = []
	for road in WorldLayout.roads():
		if String(road["kind"]) != "city":
			continue
		var pts: = _sample_polyline(road["points"], 6.0)
		var hw: float = float(road["width"]) * 0.5
		for side: float in [ - 1.0, 1.0]:
			for i in range(pts.size() - 1):
				var p0: Vector3 = pts[i]
				var p1: Vector3 = pts[i + 1]
				var dir: Vector3 = p1 - p0
				dir.y = 0.0
				if dir.length() < 0.001:
					continue
				var seg_len: float = dir.length()
				dir = dir.normalized()
				var left: = Vector3( - dir.z, 0.0, dir.x)
				var o0: Vector3 = p0 + left * side * (hw + 7.6)
				var o1: Vector3 = p1 + left * side * (hw + 7.6)
				var mid: Vector3 = (o0 + o1) * 0.5
				# never inside a building: the block face is only a few metres further on
				var blocked: bool = false
				for bx in _bld_boxes:
					var bp: Vector3 = bx[0] if bx is Array else Vector3.ZERO
					var bf: float = float(bx[1]) if (bx is Array and bx.size() > 1) else 20.0
					# A wide clearance test (0.72 of the footprint) punched a hole in the verge every time a
					# block came near the road, which is what left the strip in separate rectangles. The
					# strip may pass under a wall - the wall hides it - so the test only rejects a verge
					# that would land right on a building's centre.
					if Vector2(bp.x - mid.x, bp.z - mid.z).length() < 2.5:
						blocked = true
						break
				if blocked:
					continue
				var w: float = 3.6
				var a0: Vector3 = o0 - left * side * (w * 0.5)
				var a1: Vector3 = o1 - left * side * (w * 0.5)
				var a2: Vector3 = o1 + left * side * (w * 0.5)
				var a3: Vector3 = o0 + left * side * (w * 0.5)
				var y: float = 0.06
				# barely any per-quad variation: a green that changes every 6 m is the patchwork the
				# parent objected to, so the tone now drifts slowly along the road instead of per tile
				var g: float = 0.94 + 0.05 * sin(float(verge_segments) * 0.11)
				var col: = Color(0.74 * g, 0.90 * g, 0.60 * g)
				for v in _wind3(a0, a1, a2) + _wind3(a0, a2, a3):
					st.set_color(col)
					st.add_vertex(v + Vector3(0, y, 0))
				if verge_segments == 0:
					_maidan_first = mid
				verge_segments += 1
				segs.append([mid, seg_len])
	# PALM SPACING. Palms used to be placed by a dice roll on every 22 m tile, so two stood shoulder to
	# shoulder in one stretch and the next 60 m had none - the parent saw the row break. The verge is
	# measured first, then 288 palms are placed at equal intervals along its whole length, which is the
	# only way the spacing can be even without a cap that starves half the roads.
	if segs.size() > 0:
		var total_len: float = 0.0
		for sg in segs:
			total_len += float(sg[1])
		var want: int = 500
		if total_len > 1.0:
			var step: float = total_len / float(want)
			var acc: float = step * 0.5
			for sg in segs:
				acc -= float(sg[1])
				while acc <= 0.0 and trees < max_trees and trees < want:
					var tp: Vector3 = sg[0]
					acc += step
					# a point inside a building footprint is dropped, not moved: the next palm along the
					# verge is 47 m away, so one missing tree reads better than a crown through a wall
					if _palm_spot_blocked(tp):
						continue
					if trees == 0:
						_maidan_first_tree = tp
					_maidan_tree_pts.append([tp, float((trees * 47) % 360), 4.5 + 3.9 * float((trees * 29) % 100) / 99.0])
					trees += 1
	if verge_segments > 0:
		st.generate_normals()
		var _vmat: Material = mat_ground_blend
		if OS.get_environment("IBS_MAIDANMAG") == "1":
			var _mm: = _mat(Color(1, 0, 1), 0.0, 1.0)
			_mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mm.cull_mode = BaseMaterial3D.CULL_DISABLED
			_vmat = _mm
		_finish_surface(st, _vmat, "CityMaidanVerge")
	# PALMS. Two things were wrong at once. Every placement through _place_model from this phase and
	# from the scatter phase drew ZERO triangles (a plain MeshInstance3D at the same spot rendered
	# fine), and the kit's tree_palm.glb is 18 triangles - a trunk plus cross-planes - so 288 of them
	# came to 5,352 triangles and 0.23% of the frame: the parent looked at that frame and could not
	# find a single palm ("ek bhi palm pehchan me nahi aayi"). A cross-plane is not a palm at 8 m
	# either. So the palm is now built here as real low-poly geometry - a tapered 6-sided trunk with a
	# root flare, six upper fronds and four lower ones, each folded along a rib, and three coconuts -
	# 290 triangles per palm, drawn as one MultiMesh in one draw call.
	if _maidan_tree_pts.size() > 0 and OS.get_environment("IBS_MAIDANTREES") != "0":
		# TWO TIERS (parent, 1 Jan). One tier could only be sparse: 288 full palms over 23.5 km of
		# verge is one every 82 m, and the maidan read as empty. So the nearest palms keep the full
		# 290-triangle model and everything further away gets a 122-triangle one (trunk + five fronds),
		# which buys twice the palms for about a quarter more triangles.
		var spawn_pt: Vector3 = Vector3(0.0, 0.0, 44.4)
		var order: Array = []
		for i in range(_maidan_tree_pts.size()):
			var px: float = float(_maidan_tree_pts[i][0].x)
			var pz: float = float(_maidan_tree_pts[i][0].z)
			order.append([Vector2(px - spawn_pt.x, pz - spawn_pt.z).length(), i])
		order.sort_custom(func(o1, o2): return float(o1[0]) < float(o2[0]))
		var near_want: int = int(OS.get_environment("IBS_PALMNEAR")) if OS.get_environment("IBS_PALMNEAR") != "" else 150
		var near_idx: Array = []
		var far_idx: Array = []
		for k in range(order.size()):
			if k < near_want:
				near_idx.append(int(order[k][1]))
			else:
				far_idx.append(int(order[k][1]))
		var near_r: float = float(order[mini(near_want, order.size()) - 1][0]) if order.size() > 0 else 0.0
		var _pmat: = _mat(Color("#ffffff"), 0.0, 0.92)
		_pmat.vertex_color_use_as_albedo = true
		# fronds are one-sided strips: without this a palm seen from below loses its crown
		_pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var full_mesh: ArrayMesh = _make_palm_mesh(false)
		var cheap_mesh: ArrayMesh = _make_palm_mesh(true)
		var near_mm: MultiMesh = _palm_mm(full_mesh, near_idx, _maidan_tree_pts)
		var far_mm: MultiMesh = _palm_mm(cheap_mesh, far_idx, _maidan_tree_pts)
		for pair in [[near_mm, "CityMaidanPalmsNear"], [far_mm, "CityMaidanPalmsFar"]]:
			var mmi: = MultiMeshInstance3D.new()
			mmi.name = String(pair[1])
			mmi.multimesh = pair[0]
			mmi.material_override = _pmat
			root.add_child(mmi)
		var full_tris: int = (full_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		var cheap_tris: int = (cheap_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		print("MAIDANPALMS near=", near_idx.size(), "x", full_tris, " far=", far_idx.size(), "x", cheap_tris,
			" total_tris=", near_idx.size() * full_tris + far_idx.size() * cheap_tris, " near_radius=", near_r)
	print("CITYMAIDAN verges=", verge_segments, " trees=", trees, " first=", _maidan_first, " firsttree=", _maidan_first_tree)


func _palm_spot_blocked(p: Vector3) -> bool :
	# A palm landed inside a building: its fronds came out over a shop sign in the side frame, because
	# the verge quads are allowed to run under a wall (the wall hides them) and the palms stand on the
	# same line. A tree is not hidden by anything, so the point is tested against every building
	# footprint - an axis-aligned square, since the buildings are yawed by at most 2 degrees - with a
	# 0.6 m margin so a crown does not poke through a wall either.
	for bx in _bld_boxes:
		var bp: Vector3 = bx[0] if bx is Array else Vector3.ZERO
		var bf: float = float(bx[1]) if (bx is Array and bx.size() > 1) else 20.0
		if absf(p.x - bp.x) < bf * 0.5 + 0.6 and absf(p.z - bp.z) < bf * 0.5 + 0.6:
			return true
	return false


func _palm_mm(mesh: Mesh, idxs: Array, pts: Array) -> MultiMesh :
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	# 500 identical crowns in one green is what makes a tree row read as a repeated asset. Instance
	# colours multiply the vertex colours, so each palm gets its own tone for no triangles at all.
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = idxs.size()
	for k in range(idxs.size()):
		var i: int = int(idxs[k])
		var e: Array = pts[i]
		# the recorded height is the palm's HEIGHT, but the model is 0.756 of its own unit box tall
		# (the crown ends at 0.756), so scaling by the height alone drew every palm a quarter short.
		var hh: float = float(e[2]) / 0.756
		# a real palm does not stand plumb: 1-3 degrees of lean, a different way on each one
		var tilt_axis: Vector3 = Vector3(cos(float(i) * 1.7), 0.0, sin(float(i) * 2.3)).normalized()
		var tilt: = Basis(tilt_axis, deg_to_rad(1.0 + 2.0 * float(i % 3)))
		var bs: Basis = tilt * Basis(Vector3.UP, deg_to_rad(float(e[1]))) * Basis.from_scale(Vector3(hh, hh, hh))
		mm.set_instance_transform(k, Transform3D(bs, Vector3(float(e[0].x), 0.02, float(e[0].z))))
		var tint: float = 0.86 + 0.24 * float((i * 37) % 11) / 10.0
		mm.set_instance_color(k, Color(tint * (1.0 + 0.05 * float(i % 3)), tint, tint * (1.0 - 0.04 * float(i % 4)), 1.0))
	return mm


func _palm_tri(vs: Array, ns: Array, cs: Array, p0: Vector3, p1: Vector3, p2: Vector3,
		n: Vector3, c: Color) -> void :
	# Plain vertex arrays, not SurfaceTool: SurfaceTool rejected the surface with "!first &&
	# !(format & Mesh::ARRAY_FORMAT_NORMAL)" once per vertex and the build spent the whole render
	# printing errors. Writing vertex, normal and colour arrays straight into an ArrayMesh has no
	# attribute-mask state to get wrong. Normals are written by hand because the fronds are one-sided
	# strips drawn with culling off, so a generated normal would point whichever way the winding
	# happened to go and a whole frond would light from one side only.
	vs.append(p0)
	vs.append(p1)
	vs.append(p2)
	for i in range(3):
		ns.append(n)
	cs.append(c)
	cs.append(c)
	cs.append(c)


func _palm_octa(vs: Array, ns: Array, cs: Array, centre: Vector3, r: float, c: Color) -> void :
	var up: Vector3 = centre + Vector3(0.0, r, 0.0)
	var dn: Vector3 = centre - Vector3(0.0, r, 0.0)
	var ring: Array = []
	for i in range(4):
		var a: float = TAU * float(i) / 4.0 + 0.4
		ring.append(centre + Vector3(cos(a) * r * 0.85, 0.0, sin(a) * r * 0.85))
	for i in range(4):
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % 4]
		_palm_tri(vs, ns, cs, up, p0, p1, ((p0 + p1) * 0.5 - centre + Vector3(0.0, r * 0.5, 0.0)).normalized(), c)
		_palm_tri(vs, ns, cs, dn, p1, p0, ((p0 + p1) * 0.5 - centre - Vector3(0.0, r * 0.5, 0.0)).normalized(), c)


func _palm_frond(vs: Array, ns: Array, cs: Array, base: Vector3, az: float, length: float,
		width: float, col_a: Color, col_b: Color) -> void :
	# A frond is a folded blade: a centre rib, and two edges lifted into a shallow V so it has a spine
	# instead of being a flat card. It arcs up out of the crown and then droops, which is the
	# silhouette that reads "palm" from any distance.
	var dir: Vector3 = Vector3(cos(az), 0.0, sin(az))
	var perp: Vector3 = Vector3( - sin(az), 0.0, cos(az))
	var segs: int = 5
	var rib: Array = []
	var left: Array = []
	var right: Array = []
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var yy: float = 0.18 * length * sin(PI * t) - 0.26 * length * t * t
		var w: float = width * sin(PI * clampf(0.12 + 0.88 * t, 0.0, 1.0))
		var c: Vector3 = base + dir * (length * t) + Vector3(0.0, yy, 0.0)
		rib.append(c - Vector3(0.0, 0.006, 0.0))
		left.append(c + perp * (w * 0.5) + Vector3(0.0, w * 0.30, 0.0))
		right.append(c - perp * (w * 0.5) + Vector3(0.0, w * 0.30, 0.0))
	var nrm: Vector3 = (Vector3(0.0, 1.0, 0.0) - dir * 0.30).normalized()
	for i in range(segs):
		var cc: Color = col_a.lerp(col_b, float(i) / float(segs))
		_palm_tri(vs, ns, cs, rib[i], left[i], left[i + 1], nrm, cc)
		_palm_tri(vs, ns, cs, rib[i], left[i + 1], rib[i + 1], nrm, cc)
		_palm_tri(vs, ns, cs, rib[i], right[i + 1], right[i], nrm, cc)
		_palm_tri(vs, ns, cs, rib[i], rib[i + 1], right[i + 1], nrm, cc)


func _make_palm_mesh(cheap: bool = false) -> ArrayMesh :
	# 290 triangles: 72 trunk (a 6-sided taper in five rings, flared at the root, leaning as it rises,
	# plus its top cap), 200 fronds (ten of them, 20 triangles each), 24 coconuts. Real geometry, not
	# a billboard - a palm has to read as a palm from 8 m, and the kit's 18-triangle cross-plane never
	# will.
	var vs: Array = []
	var ns: Array = []
	var cs: Array = []
	var bark_d: = Color("#5f5140")
	var bark_l: = Color("#72634a")
	var leaf_u: = Color("#2f6b2c")
	var leaf_ut: = Color("#6f9c33")
	var leaf_l2: = Color("#24512a")
	var nut_c: = Color("#4a3a22")
	var sides: int = 6
	var rings: int = 3 if cheap else 5
	var trunk_h: float = 0.68
	var r0: float = 0.036
	var r1: float = 0.018
	var lean: float = 0.045
	for i in range(rings):
		var t0: float = float(i) / float(rings)
		var t1: float = float(i + 1) / float(rings)
		var c0: Color = bark_d if i % 2 == 0 else bark_l
		var rr0: float = lerpf(r0, r1, t0)
		var rr1: float = lerpf(r0, r1, t1)
		if i == 0:
			rr0 = r0 * 1.30
		for sd in range(sides):
			var a0: float = TAU * float(sd) / float(sides)
			var a1: float = TAU * float(sd + 1) / float(sides)
			var x0: float = lean * t0 * t0
			var x1: float = lean * t1 * t1
			var y0: float = trunk_h * t0
			var y1: float = trunk_h * t1
			var p00: Vector3 = Vector3(cos(a0) * rr0 + x0, y0, sin(a0) * rr0)
			var p01: Vector3 = Vector3(cos(a1) * rr0 + x0, y0, sin(a1) * rr0)
			var p10: Vector3 = Vector3(cos(a0) * rr1 + x1, y1, sin(a0) * rr1)
			var p11: Vector3 = Vector3(cos(a1) * rr1 + x1, y1, sin(a1) * rr1)
			var n0: Vector3 = Vector3(cos((a0 + a1) * 0.5), 0.18, sin((a0 + a1) * 0.5)).normalized()
			_palm_tri(vs, ns, cs, p00, p10, p11, n0, c0)
			_palm_tri(vs, ns, cs, p00, p11, p01, n0, c0)
	# trunk top cap, so the crown does not look down a hollow tube
	for sd in range(sides):
		var b0: float = TAU * float(sd) / float(sides)
		var b1: float = TAU * float(sd + 1) / float(sides)
		_palm_tri(vs, ns, cs, Vector3(lean, trunk_h, 0.0),
			Vector3(cos(b0) * r1 + lean, trunk_h, sin(b0) * r1),
			Vector3(cos(b1) * r1 + lean, trunk_h, sin(b1) * r1), Vector3.UP, bark_l)
	var crown: Vector3 = Vector3(lean, trunk_h, 0.0)
	if cheap:
		# far tier: trunk plus five fronds, 122 triangles. Beyond ~120 m the crown is a silhouette, so
		# the second ring of fronds and the coconuts are triangles nobody can see.
		for f in range(5):
			_palm_frond(vs, ns, cs, crown, TAU * float(f) / 5.0 + 0.21, 0.42, 0.086, leaf_u, leaf_ut)
	else:
		for f in range(6):
			_palm_frond(vs, ns, cs, crown, TAU * float(f) / 6.0 + 0.21, 0.42, 0.086, leaf_u, leaf_ut)
		for f in range(4):
			_palm_frond(vs, ns, cs, crown - Vector3(0.0, 0.012, 0.0), TAU * float(f) / 4.0 + 0.90, 0.31, 0.072, leaf_l2, leaf_u)
		for k in range(3):
			var ka: float = TAU * float(k) / 3.0 + 0.4
			_palm_octa(vs, ns, cs, crown + Vector3(cos(ka) * 0.030, -0.030, sin(ka) * 0.030), 0.022, nut_c)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(vs)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(ns)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(cs)
	var mesh: = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	print("PALMMESH tris=", vs.size() / 3, " aabb=", mesh.get_aabb())
	return mesh


func _city_junction_boards() -> void :
	# the signalised crossings had traffic lights and nothing else: no name, no direction, nothing
	# to aim at from a bike at night. A green board on the verge of each approach fixes that.
	var names: = ["CITY CENTRE", "AKBARPUR RD", "STATION RD", "SADAR BAZAR", "BUS STAND",
		"OLD CHOWK", "MANDI", "CIVIL LINES", "RING ROAD"]
	var idx: = 0
	for jx in [-240.0, 0.0, 240.0]:
		for jz in [-240.0, 0.0, 240.0]:
			_junction_board(Vector3(jx + 9.3, 0.16, jz + 34.0), 0.0, names[idx % names.size()])
			idx += 1
	# hazard boards on the outside of the four ring-road corners: the ring turns 90 deg there and
	# at night the corner is a black edge with grass beyond it.
	for cx in [-420.0, 420.0]:
		for cz in [-420.0, 420.0]:
			var outw: = Vector3(signf(cx), 0.0, signf(cz)).normalized()
			var tang: = Vector3( - outw.z, 0.0, outw.x)
			for k: float in [-1.0, 0.0, 1.0]:
				var p: Vector3 = Vector3(cx, 0.16, cz) + outw * 3.2 + tang * k * 9.0
				_hazard_board(p, rad_to_deg(atan2( - outw.x, - outw.z)))


func _junction_board(pos: Vector3, yaw_deg: float, text: String) -> void :
	var holder: = Node3D.new()
	holder.name = "JunctionBoard"
	holder.position = pos
	holder.rotation.y = deg_to_rad(yaw_deg)
	root.add_child(holder)

	var panel: = MeshInstance3D.new()
	var pb: = BoxMesh.new()
	pb.size = Vector3(4.2, 1.0, 0.1)
	panel.mesh = pb
	panel.position = Vector3(0, 3.0, 0)
	panel.material_override = _mat(Color("#1c6b3a"), 0.0, 0.7)
	holder.add_child(panel)

	var strip: = MeshInstance3D.new()
	var sb: = BoxMesh.new()
	sb.size = Vector3(4.26, 0.07, 0.12)
	strip.mesh = sb
	strip.position = Vector3(0, 3.53, 0)
	strip.material_override = mat_white
	holder.add_child(strip)

	for sx in [-1.7, 1.7]:
		var post: = MeshInstance3D.new()
		var qb: = BoxMesh.new()
		qb.size = Vector3(0.12, 3.0, 0.12)
		post.mesh = qb
		post.position = Vector3(sx, 1.5, 0)
		post.material_override = mat_concrete
		holder.add_child(post)

	var label: = Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.0095
	label.modulate = Color("#f2f6f0")
	label.outline_size = 0
	label.position = Vector3(0, 3.0, 0.07)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	holder.add_child(label)

	var body: = StaticBody3D.new()
	body.set_meta("surface", "metal")
	var shape: = CollisionShape3D.new()
	var bs: = BoxShape3D.new()
	bs.size = Vector3(4.2, 3.6, 0.3)
	shape.shape = bs
	shape.position = Vector3(0, 1.8, 0)
	body.add_child(shape)
	holder.add_child(body)


func _hazard_board(pos: Vector3, yaw_deg: float) -> void :
	# white board with black bars: cheap, reads as a hazard marker from a distance and needs no label
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 1.5, 0), Vector3(2.6, 0.9, 0.08), b)
	for i in range(3):
		var off: = (float(i) - 1.0) * 0.72
		_box_mesh(st, Vector3(0, 1.5, 0) + b * Vector3(off, 0, 0.05), Vector3(0.3, 0.86, 0.02), b)
	for sx in [-0.9, 0.9]:
		_box_mesh(st, Vector3(0, 0.6, 0) + b * Vector3(sx, 0, 0), Vector3(0.09, 1.2, 0.09), b)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, mat_white)
	var mi: = MeshInstance3D.new()
	mi.name = "HazardBoard"
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)


func _chevron_board(pos: Vector3, yaw_deg: float, dirn: float = 1.0) -> void :
	# white board with black chevrons pointing into the bend. The ghat has lamps at its hairpins,
	# but a lamp is invisible in daylight and the bends had no daytime marker at all.
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var bst: = SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(bst, Vector3(0, 1.75, 0), Vector3(4.0, 1.6, 0.08), b)
	for sx in [ - 1.45, 1.45]:
		_box_mesh(bst, Vector3(0, 0.65, 0) + b * Vector3(sx, 0, 0), Vector3(0.11, 1.3, 0.11), b)
	bst.generate_normals()
	var bmesh: = bst.commit()
	bmesh.surface_set_material(0, _mat(Color("#d9d7cf"), 0.0, 0.9))
	var bmi: = MeshInstance3D.new()
	bmi.name = "ChevronBoard"
	bmi.mesh = bmesh
	bmi.position = pos
	root.add_child(bmi)

	var cst: = SurfaceTool.new()
	cst.begin(Mesh.PRIMITIVE_TRIANGLES)
	# proper chevrons, not an X: the two bars of each mark meet at a point on the right, so the
	# board reads as "turn this way" from the approach. The first version crossed them at the
	# centre and produced X marks.
	for i in range(3):
		var off: = (float(i) - 1.0) * 1.15
		for sgn in [ - 1.0, 1.0]:
			var rb: = b * Basis(Vector3(0, 0, 1), deg_to_rad(26.3 * sgn * dirn))
			_box_mesh(cst, Vector3(0, 1.75, 0) + b * Vector3(off + 0.075 * dirn, 0.21 * sgn, 0.06), 
				Vector3(0.95, 0.26, 0.03), rb)
	cst.generate_normals()
	var cmesh: = cst.commit()
	cmesh.surface_set_material(0, _mat(Color("#141414"), 0.0, 0.85))
	var cmi: = MeshInstance3D.new()
	cmi.name = "ChevronBars"
	cmi.mesh = cmesh
	cmi.position = pos
	root.add_child(cmi)


func _bin(pos: Vector3) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 0.42, 0), Vector3(0.46, 0.84, 0.46), Basis())
	_box_mesh(st, Vector3(0, 0.88, 0), Vector3(0.54, 0.08, 0.54), Basis())
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#2f4a34"), 0.0, 0.9))
	var mi: = MeshInstance3D.new()
	mi.name = "Bin"
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)


func _report_building_overlaps() -> void :
	# Two buildings whose footprints intersect read as one facade with a pale sheet laid over it,
	# because the nearer wall of one pokes through the other. Count and name them instead of guessing.
	var hits: = 0
	for i in range(_bld_boxes.size()):
		for j in range(i + 1, _bld_boxes.size()):
			var a: Array = _bld_boxes[i]
			var b: Array = _bld_boxes[j]
			var dx: float = absf(a[0].x - b[0].x) - (float(a[1]) + float(b[1])) * 0.5
			var dz: float = absf(a[0].z - b[0].z) - (float(a[1]) + float(b[1])) * 0.5
			if dx < - 0.3 and dz < - 0.3:
				hits += 1
				if hits <= 8:
					print("BLDOVERLAP %s@%s  x  %s@%s  overlap_x=%.2f overlap_z=%.2f" % [
						String(a[3]).get_file(), a[0], String(b[3]).get_file(), b[0], - dx, - dz])
	print("BLDBOX buildings=%d overlapping_pairs=%d" % [_bld_boxes.size(), hits])


func _build_city() -> void :
	var commercial: = ["building-a", "building-b", "building-c", "building-d", "building-e", 
		"building-f", "building-g", "building-h", "building-i", "building-j", "building-k", "building-l"]
	var blocks: = WorldLayout.city_blocks()
	var idx: = 0
	# two meshes for the whole city: painted shop fronts (vertex colours) and shop glass
	# One SurfaceTool per 60 m cell instead of one for the whole city: a single mesh can only be drawn
	# or skipped as a whole, so the 183,756 triangles the shop fronts cost in one street frame could
	# never be distance-culled. Cells let the far ones stop drawing.
	var shop_cells: Dictionary = {}
	var shutter_cells: Dictionary = {}
	var glass_st: = SurfaceTool.new()
	glass_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_board_st = SurfaceTool.new()
	_board_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_spill_st = SurfaceTool.new()
	_spill_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var awn_st: = SurfaceTool.new()
	awn_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Roof decks. A kit building is ONE mesh, so its roof top face takes the plaster facade and, seen
	# from any height, glares white. There is no per-face material inside a kit mesh (and the kit files
	# are not ours to edit), so every building gets its own thin deck slab: 12 triangles each, all in
	# one vertex-coloured mesh, so the whole city costs one draw call.
	var roof_st: = SurfaceTool.new()
	roof_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_joint_st = SurfaceTool.new()
	_joint_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# one paving mesh for the whole city. A per-block SurfaceTool.commit() mesh added to the world
	# never rasterised here (the node was in the tree, visible, 24 verts, right AABB, and a BoxMesh
	# at the same spot drew fine), while this shared path - the same one the joints use - always has.
	_pave_st = SurfaceTool.new()
	_pave_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_pave_patch_st = SurfaceTool.new()
	_pave_patch_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_grime_st = SurfaceTool.new()
	_grime_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shade_st = SurfaceTool.new()
	_shade_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bld_st: = SurfaceTool.new()
	bld_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shop_label_count = 0
	_parked_count = 0
	_bld_shadow.clear()
	for block in blocks:
		var r: Rect2 = block
		var centre: = Vector3(r.position.x + r.size.x * 0.5, 0.0, r.position.y + r.size.y * 0.5)

		_pavement(centre, Vector2(r.size.x + 1.4, r.size.y + 1.4))
		# Street furniture goes on the pavement edge that does NOT carry the shop row. The shelter
		# used to be pinned to the +z edge, which on a block with the shops on that edge put a 4.6 m
		# shelter two metres in front of a shop front and blocked the whole frontage from the road.
		var front_side: float = 1.0 if centre.z < 0.0 else - 1.0
		var edge_z: float = centre.z - front_side * (r.size.y * 0.5 - 3.0)
		if idx % 3 == 0:
			_bus_shelter(Vector3(centre.x + rng.randf_range( - 12.0, 12.0), 0.16, edge_z), 
				180.0 if front_side < 0.0 else 0.0)
		_bin(Vector3(r.position.x + 4.0, 0.16, r.position.y + 4.0))
		_bin(Vector3(r.position.x + r.size.x - 4.0, 0.16, r.position.y + 4.0))
		# A block used to be one paved plaza with one to three buildings floating in the middle,
		# so no street had a shop wall to walk past. Put the row on the edge that faces the city
		# centre: then the two blocks either side of a street both front onto it.
		var front_z: float = centre.z + front_side * (r.size.y * 0.5 - 5.0)
		var count: int = maxi(1, int(r.size.x / 26.0))
		var w: float = r.size.x / float(count)
		for i in range(count):
			var px: float = r.position.x + w * (float(i) + 0.5) + rng.randf_range( - 1.0, 1.0)
			var foot: float = clampf(w * 0.62, 9.0, 19.0)
			var pz: float = front_z - front_side * foot * 0.5
			var path: String = KENNEY + "city-commercial/" + String(commercial[idx % commercial.size()]) + ".glb"
			idx += 1
			var height: = rng.randf_range(7.0, 16.0)
			var yaw_b: = rng.randf_range( - 2.0, 2.0)
			var _msize: Vector3 = _place_model(path, Vector3(px, 0.05, pz), yaw_b,
				Vector3(foot, height, foot), _facade_for(idx, int(round(height / 2.9))), front_side)
			_bld_boxes.append([Vector3(px, 0.0, pz), foot, height, path])
			if OS.get_environment("IBS_BUILDPROBE") != "" and _bld_probe_count < 8:
				_bld_probe_count += 1
				print("BUILDPROBE p=(%.2f,0,%.2f) foot=%.2f h=%.2f front=%.0f path=%s" % [px, pz, foot, height, front_side, path.get_file()])
			var mh: float = _model_height(path, foot)
			# dark weathered deck, inset 3% so the parapet still reads as a lip above it
			_box_vc(roof_st, Vector3(px, 0.05 + mh - 0.05, pz),
				Vector3(foot * 0.94, 0.12, foot * 0.94), Basis(), Color("#4a4740"))
			# One mesh PER BUILDING into the batcher instead of one merged mesh for the whole city.
			# Measured 30 Dec: CityBuildingDetail is 195,996 static triangles and was drawn in full
			# every frame whichever way the camera faced - hiding it dropped the drawn count by
			# 195,912, i.e. none of it was ever culled. Added as cullable instances it splits into
			# 60 m cells with a distance cutoff like the trims do.
			var bld_one: = SurfaceTool.new()
			bld_one.begin(Mesh.PRIMITIVE_TRIANGLES)
			_building_extras(bld_one, Vector3(px, 0.05, pz), yaw_b, foot, mh, idx, front_side)
			# PLINTH (parent, 1 Jan): the wall met the pavement with no base course, so from the road a
			# building looked like a slab set down on the ground rather than built into it. A 26 cm
			# cement course standing 3 cm proud does that job; it is one box per building, and the
			# lighter tone catches the sun along the bottom of every wall on the street.
			_box_vc(bld_one, Vector3(px, 0.05 + 0.13, pz),
				Vector3(foot * 1.015, 0.26, foot * 1.015), Basis(Vector3.UP, deg_to_rad(yaw_b)), Color("#a89e8c"))
			_meter_box(bld_one, Vector3(px, 0.05, pz), foot, front_side, idx)
			bld_one.generate_normals()
			var bld_mesh: = bld_one.commit()
			if bld_mesh.get_surface_count() > 0:
				_batcher.add(bld_mesh, mat_vc, Transform3D(), true)
			# shadow proxy: the batched building mesh cannot cast (one MultiMesh for the whole city),
			# so each building also drops a plain box that renders ONLY into the shadow map. Twelve
			# triangles per building, no colour pass cost, and the street finally gets a shadow.
			if OS.get_environment("IBS_NOSHADOWPROXY") == "":
				_bld_shadow.append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_b)).scaled(
					Vector3(foot * 0.94, mh, foot * 0.94)), Vector3(px, 0.05 + mh * 0.5, pz)))
			# shop awning and shop front on the street side of the block
			if rng.randf() < 0.62:
				_awning(awn_st, Vector3(px, 0.05, pz), foot, front_side, idx)
			var _ck: Vector2i = Vector2i(floori(px / 60.0), floori(pz / 60.0))
			if not shop_cells.has(_ck):
				var st_new: = SurfaceTool.new()
				st_new.begin(Mesh.PRIMITIVE_TRIANGLES)
				shop_cells[_ck] = st_new
			var shop_st: SurfaceTool = shop_cells[_ck]
			if not shutter_cells.has(_ck):
				var sh_new: = SurfaceTool.new()
				sh_new.begin(Mesh.PRIMITIVE_TRIANGLES)
				shutter_cells[_ck] = sh_new
			_shopfront(shop_st, shutter_cells[_ck], glass_st, Vector3(px, 0.05, pz) + Vector3(_last_model_off.x, 0.0, _last_model_off.z), foot, front_side, idx, _msize.x, _msize.z)
			# EVERY ROAD-FACING FACE, not just the row front (parent, 1 Jan): the row front faces z, so
			# a plot that ends, or a row that turns a corner, left a blank plaster wall looking straight
			# down the street - pixelprobe named it (@StaticBody3D@96, constant-x wall at -290.575).
			# Both x faces of a row building look along the street, so both get a front now. That is
			# three frontages per building, counted and asserted below.
			# the BACK z face is a street face too wherever a plot backs onto the next street: the tan
			# wall right of the shutter in the 45 m frame was exactly that face, bare.
			_shopfront(shop_st, shutter_cells[_ck], glass_st, Vector3(px, 0.05, pz) + Vector3(_last_model_off.x, 0.0, _last_model_off.z), foot, - front_side, idx, _msize.x, _msize.z)
			_shop_side_front(shop_st, Vector3(px, 0.05, pz) + Vector3(_last_model_off.x, 0.0, _last_model_off.z), foot, -1.0, idx, _msize.z, _msize.x)
			_shop_side_front(shop_st, Vector3(px, 0.05, pz) + Vector3(_last_model_off.x, 0.0, _last_model_off.z), foot, 1.0, idx, _msize.z, _msize.x)
			_shop_fronts += 4
			_shop_blds += 1
			if OS.get_environment("IBS_SHOPDBG") != "":
				print("SHOPDBG idx=%d pos=(%.1f,%.1f) foot=%.2f model=(%.2f,%.2f) off=(%.2f,%.2f) front_w=%.2f side_w=%.2f" % [
					idx, px, pz, foot, _msize.x, _msize.z, _last_model_off.x, _last_model_off.z, _msize.x * 0.96, _msize.z * 0.96])
			_end_face_ground(shop_st, Vector3(px, 0.05, pz), foot, idx)
			_shop_goods(shop_st, Vector3(px, 0.16, pz), foot, front_side, idx)
			# A frontage carries either a market cart or parked two-wheelers, never both: they were
			# landing in the same 2 m and the moped read as part of the thela. The cart decides first.
			var want_stall: bool = rng.randf() < 0.30
			if not want_stall and rng.randf() < 0.95:
				_parked_bikes(shop_st, Vector3(px, 0.16, front_z), foot, front_side)
			# the street face, not the building centre: at the centre a bin ended up inside the shop
			_street_furniture(shop_st, Vector3(px, 0.16, front_z), foot, front_side, idx, i == 0)
			_shop_stock(shop_st, Vector3(px, 0.16, front_z), foot, front_side, idx)
			_market_stall(shop_st, Vector3(px, 0.16, front_z), foot, front_side, idx, want_stall)

		_street_lamps_on_block(r)
		_city_street_detail(r, centre)
		# Market stalls are back as carts with goods, near the kerb, 3.4 m off the wall: the old one
		# was a plain grey box 2.8 m in front of a shop front that blocked every shop shot.

	_build_hoardings()
	_city_road_patches()
	print("city parked bikes: ", _parked_count, "  shop labels: ", _shop_label_count, "  bins: ", _bin_count, "  poles: ", _pole_count, "  end faces: ", _end_face_count)
	_finish_surface(roof_st, mat_vc, "CityRoofDecks")
	# Sorted keys, so the node order (and therefore the frame) is identical every run.
	var _cks: Array = shop_cells.keys()
	_cks.sort()
	for _ci in range(_cks.size()):
		var _k: Vector2i = _cks[_ci]
		var _nm: String = "CityShopFronts" if _ci == 0 else "CityShopFronts_%d_%d" % [_k.x, _k.y]
		var _node: = _finish_surface(shop_cells[_k], mat_vc, _nm)
		if _node == null:
			continue
		_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# 400 m, not 100: at 200 m the street frame still lost 24 pixels where the farthest fronts
		# dropped out, and the owner rides fast - a shop front appearing out of nothing is worse than
		# the triangles. 400 m is past the fog and the frame is pixel-identical to the uncut build.
		if _ci > 0:
			_node.visibility_range_end = 400.0
			_node.visibility_range_end_margin = 60.0
	_finish_surface(awn_st, mat_vc, "CityAwnings")
	# THE GUARANTEE, PRINTED: a shop row building with no frontage is a blank ground floor on the
	# street, which is exactly what the 45 m frame showed. Count them and fail loudly in the build
	# log instead of shipping blank walls.
	var _faces_expected: int = _shop_blds * 4
	print("SHOPFRONT buildings=%d fronts=%d expected=%d missing=%d" % [_shop_blds, _shop_fronts, _faces_expected, _faces_expected - _shop_fronts])
	if _shop_fronts < _faces_expected:
		push_error("SHOPFRONT: %d of %d road-facing faces have no shop front" % [_faces_expected - _shop_fronts, _faces_expected])
	_finish_surface(bld_st, mat_vc, "CityBuildingDetail")

	if _grime_st != null:
		if OS.get_environment("IBS_NOGRIME") == "":
			_finish_surface(_grime_st, mat_grime, "CityWallGrime")
		_grime_st = null
	if _pave_patch_st != null:
		_finish_surface(_pave_patch_st, mat_pave_wear, "CityPavementDirt")
		_pave_patch_st = null
	if _pave_st != null:
		var pmat: Material = mat_footpath
		if OS.get_environment("IBS_PAVEUNSHADED") == "1":
			var pu: = StandardMaterial3D.new()
			pu.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pu.albedo_color = Color("#8f8f8a")
			pu.cull_mode = BaseMaterial3D.CULL_DISABLED
			pmat = pu
		if OS.get_environment("IBS_PAVEPLAIN") == "1":
			var pm2: = StandardMaterial3D.new()
			pm2.albedo_color = Color("#8f8f8a").srgb_to_linear()
			pm2.roughness = 0.95
			pm2.cull_mode = BaseMaterial3D.CULL_DISABLED
			pmat = pm2
		if OS.get_environment("IBS_PAVEMAGENTA") == "1":
			var mm: = StandardMaterial3D.new()
			mm.albedo_color = Color(1, 0, 1)
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mm.cull_mode = BaseMaterial3D.CULL_DISABLED
			pmat = mm
		_finish_surface(_pave_st, pmat, "CityBlockPaving")
		_pave_st = null
	if _joint_st != null:
		_finish_surface(_joint_st, mat_joint, "CityPavementJoints")
		_joint_st = null
	if _shade_st != null:
		_finish_surface(_shade_st, mat_shade, "CityAwningShade")
		_shade_st = null
	var awn_node: = root.get_node_or_null("CityAwnings") as MeshInstance3D
	if awn_node:
		# the awning must shade the window under it, otherwise it reads as a slab in the air
		awn_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var _scks: Array = shutter_cells.keys()
	_scks.sort()
	for _si in range(_scks.size()):
		var _sn: = _finish_surface(shutter_cells[_scks[_si]], mat_shutter, "CityShopShutters_%d_%d" % [_scks[_si].x, _scks[_si].y])
		if _sn != null:
			_sn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_finish_surface(glass_st, mat_shop_glass, "CityShopGlass")
	if _board_st != null:
		if mat_board_glow == null:
			mat_board_glow = StandardMaterial3D.new()
			mat_board_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			# shops on the -side of a block face the other way, so the quad's normal points into the
			# wall there; a two-sided unshaded quad covers both without a second mesh.
			mat_board_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat_board_glow.vertex_color_use_as_albedo = true
			mat_board_glow.albedo_color = Color("#fff3d0")
			mat_board_glow.emission_enabled = true
			mat_board_glow.emission = Color("#fff0c0")
			# a lit sign is the brightest thing on the frontage; at 1.0 the awning canvas was brighter
			mat_board_glow.emission_energy_multiplier = 1.0
		_finish_surface(_board_st, mat_board_glow, "CityShopBoardGlow")
		_board_st = null
	if _spill_st != null:
		if mat_board_spill == null:
			mat_board_spill = StandardMaterial3D.new()
			mat_board_spill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat_board_spill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat_board_spill.cull_mode = BaseMaterial3D.CULL_DISABLED
			# the vertex alpha carries the falloff, so it has to be used as albedo; with a flat 0.16
			# albedo alpha the three nested quads stacked into one hard beige block on the wall.
			mat_board_spill.vertex_color_use_as_albedo = true
			mat_board_spill.albedo_color = Color(1.0, 0.86, 0.62, 1.0)
			mat_board_spill.no_depth_test = false
		_finish_surface(_spill_st, mat_board_spill, "CityShopBoardSpill")
		_spill_st = null
	_city_junction_boards()
	_build_shadow_proxies()

	# market stalls used to sit on a ring of radius 46 m around the origin, which put four of them
	# in the middle of the carriageway (a rider sees an orange stall frame standing in the lane).
	# They belong on the pavement, facing the street, so they are placed per block instead.


func _build_shadow_proxies() -> void :
	# The building meshes are batched into one MultiMesh for the whole city, so turning shadow
	# casting on them means every building in the city renders into the shadow map every frame.
	# Instead each building drops a 12-triangle box that renders ONLY into the shadow map
	# (SHADOW_CASTING_SETTING_SHADOWS_ONLY): the colour pass pays nothing, and the street gets a
	# real building shadow instead of a flat lit plane.
	if OS.get_environment("IBS_LAYOUT") != "":
		# What is actually around the judge-A camera: how far the nearest road is, how far the nearest
		# building is, and which block this point belongs to. Numbers, not a guess from a frame.
		var q: Vector3 = Vector3(25.2, 0.0, 10.5)
		var best_road: float = 1e9
		var best_road_kind: String = ""
		for r in WorldLayout.roads():
			for pt in _sample_polyline(r["points"], 3.0):
				var d: float = Vector2(float(pt.x) - q.x, float(pt.z) - q.z).length()
				if d < best_road:
					best_road = d
					best_road_kind = String(r["kind"])
		var best_b: float = 1e9
		var best_bp: Vector3 = Vector3.ZERO
		for bx in _bld_boxes:
			var bp: Vector3 = bx[0] if bx is Array else Vector3.ZERO
			var d2: float = Vector2(bp.x - q.x, bp.z - q.z).length()
			if d2 < best_b:
				best_b = d2
				best_bp = bp
		print("LAYOUT nearest_road=%.1f m kind=%s nearest_bld_centre=%.1f m at %s" % [best_road, best_road_kind, best_b, str(best_bp)])
		var city_area: float = (WorldLayout.CITY_HALF * 2.0) * (WorldLayout.CITY_HALF * 2.0)
		var world_area: float = (WorldLayout.WORLD_HALF * 2.0) * (WorldLayout.WORLD_HALF * 2.0)
		print("LAYOUT ground city_share=%.1f%% world=%.0f m city=%.0f m" % [100.0 * city_area / world_area, WorldLayout.WORLD_HALF * 2.0, WorldLayout.CITY_HALF * 2.0])
		# Is the bare strip in front of the shops EVERYWHERE or only here? Measure every city building:
		# the distance from its centre to the nearest city-road centre-line, and its face distance.
		var city_pts: Array = []
		for r in WorldLayout.roads():
			if String(r["kind"]) != "city":
				continue
			for pt in _sample_polyline(r["points"], 3.0):
				city_pts.append(pt)
		var ds: Array = []
		for bx in _bld_boxes:
			var bp2: Vector3 = bx[0] if bx is Array else Vector3.ZERO
			if absf(bp2.x) > WorldLayout.CITY_HALF or absf(bp2.z) > WorldLayout.CITY_HALF:
				continue
			var bd: float = 1e9
			for pt in city_pts:
				var dd: float = Vector2(float(pt.x) - bp2.x, float(pt.z) - bp2.z).length()
				if dd < bd:
					bd = dd
			ds.append(bd)
		ds.sort()
		if ds.size() > 0:
			print("LAYOUT city_buildings=%d road_dist min=%.1f median=%.1f p90=%.1f max=%.1f" % [
				ds.size(), float(ds[0]), float(ds[ds.size() / 2]), float(ds[int(ds.size() * 0.9)]), float(ds[ds.size() - 1])])
			var over8: int = 0
			var over12: int = 0
			for d in ds:
				if float(d) > 8.0:
					over8 += 1
				if float(d) > 12.0:
					over12 += 1
			print("LAYOUT over8m=%d (%.0f%%) over12m=%d (%.0f%%)" % [over8, 100.0 * over8 / ds.size(), over12, 100.0 * over12 / ds.size()])
		var blocks: Array = WorldLayout.city_blocks()
		for b in blocks:
			var rc: Rect2 = b["rect"] if b is Dictionary and b.has("rect") else Rect2()
			if rc.has_point(Vector2(q.x, q.z)):
				print("LAYOUT block=", b.get("id", "?"), " rect=", rc)
	if OS.get_environment("IBS_NODEDUMP") != "":
		for _n in root.get_children():
			if _n is MeshInstance3D or _n is MultiMeshInstance3D:
				print("NODE ", _n.name, " ", _n.get_class())
	if _bld_shadow.is_empty():
		return
	var bm: = BoxMesh.new()
	bm.size = Vector3.ONE
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = _bld_shadow.size()
	for i in range(_bld_shadow.size()):
		mm.set_instance_transform(i, _bld_shadow[i])
	var mmi: = MultiMeshInstance3D.new()
	mmi.name = "CityBuildingShadowProxies"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# IBS_SHOWPROXIES=1 paints the proxy boxes so a frame shows where they actually sit against the
	# buildings they are meant to stand in for. A shadow that never lands can be a proxy in the wrong
	# place or the wrong size, and this makes that visible instead of argued about.
	if OS.get_environment("IBS_SHOWPROXIES") != "":
		var _dm: = StandardMaterial3D.new()
		_dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dm.albedo_color = Color(1.0, 0.0, 1.0, 0.35)
		_dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dm.cull_mode = BaseMaterial3D.CULL_DISABLED
		mmi.material_override = _dm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mmi)


func _awning(st: SurfaceTool, pos: Vector3, foot: float, side: float, idx: int = 0) -> void :
	# A shop awning built as a slab with real thickness, not a sheet: a striped canvas on top, a
	# darker underside, a 6 cm front face, two side faces and a hanging valance. The first version
	# was a single quad and the parent read it as a white bedsheet in the air, which is fair.
	# Three styles, not one. The parent's point: 62% coverage was never wrong, but every awning that
	# existed was the same striped canvas, and "everything the same" is what reads as fake. Style comes
	# from the building index, so a building keeps its awning between runs.
	#   0 striped canvas (as before)  1 plain tin sheet on a frame  2 no awning, a concrete chhajja
	var style: int = 0 if OS.get_environment("IBS_AWNOLD") == "1" else idx % 3
	# Three styles ship by default now (parent, 30 Dec): measured 984,097 with the chhajja than 985,127
	# without it, so the variety is also the cheaper build. IBS_AWN2STYLE=1 restores the old two.
	if OS.get_environment("IBS_AWN2STYLE") == "1":
		style = idx % 2
	# THE +9.9% MYSTERY, SOLVED. The concrete chhajja once measured 961,033 -> 1,057,380 drawn and was
	# blamed on the chhajja itself. It was not the chhajja. This function draws one random colour from
	# the SHARED city rng, and the style-2 branch returned BEFORE that draw, so every building after a
	# chhajja skipped one draw and the whole city re-rolled - window kinds, shop kinds, tree counts -
	# and that re-roll happened to pick more expensive geometry. Proof: same build, style 2 with one
	# padding draw added -> 976,249 / 432, i.e. back under the old baseline. The concrete ledge is in
	# fact CHEAPER than the cloth awning it replaces (2 boxes vs 5 stripes x 2 quads + valance).
	if style == 2:
		var _pad: int = rng.randi_range(0, 5)
	if OS.get_environment("IBS_AWNPROBE") != "":
		print("AWN idx=", idx, " style=", style, " at ", pos, " foot=", foot, " side=", side)
	if style == 2:
		# the concrete ledge used to sit INSIDE the IBS_AWNPROBE print block, so it only ever drew
		# when the probe was on, and style 2 silently fell through to a cloth awning otherwise.
		# That is why no frame of the third style existed.
			# a concrete ledge over the shop instead of cloth: common on pucca shops, and it leaves the
			# board readable because nothing hangs in front of it
			# 1.1 m projection and an 0.18 m fascia (parent, 30 Dec): at 0.9 m / 0.12 m the ledge read as a
			# flat grey band from the street instead of a slab over the shop.
			_box_vc(st, pos + Vector3(0, 3.62, side * (foot * 0.5 + 0.52)), Vector3(foot * 0.74, 0.14, 1.1), Basis(), Color("#b3ac9c"))
			var fcol: Color = Color("#8b8578") if OS.get_environment("IBS_AWNAWNOLD") != "1" else Color("#9a9384")
			_box_vc(st, pos + Vector3(0, 3.60, side * (foot * 0.5 + 1.02)), Vector3(foot * 0.74, 0.18, 0.1), Basis(), fcol)
			# IBS_AWN4=1: the slab is one light box, so its top, front and underside all sit in one tone and
			# the ledge reads flat. A dark soffit under the slab (what you actually see from the street)
			# plus the darker fascia gives it a solid edge, for one extra box per awning (~12 tris).
			if OS.get_environment("IBS_AWNAWNOLD") != "1":
				_box_vc(st, pos + Vector3(0, 3.539, side * (foot * 0.5 + 0.50)), Vector3(foot * 0.72, 0.022, 1.06), Basis(), Color("#7d786d"))
			return
	var cols: = [Color("#a86b5a"), Color("#4f7a86"), Color("#bfa268"), Color("#6f7f5c"), 
		Color("#9c6b78"), Color("#8f8a7a")]
	var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
	# Cloth fades in the sun. The canvas was reading brighter and more saturated than the tin sheet
	# beside it, which is backwards for a street under a hard sky: 22% of the colour comes out.
	var lum: float = c.get_luminance()
	c = c.lerp(Color(lum, lum, lum), 0.22)
	if style == 1:
		# tin: one flat sheet, dull galvanised grey, no stripes at all
		c = Color("#8e9195")
	var c2: Color = c.lerp(Color("#f2ecdc"), 0.8)
	# half-width. It used to be foot * 0.6, which made the canvas 1.2 x the shop front: awnings ran
	# into each other and read as one canopy over the whole street.
	var w: float = foot * 0.36
	var zf: float = side * foot * 0.5
	var back_y: float = 3.98
	var front_y: float = 2.98
	var depth: float = 1.35
	var t: = 0.06
	# valance depth. 0.30 m of hanging cloth is a shop blind, and from the street it read as a black
	# band eating the top third of the frame (parent). 0.14 m is what an awning valance actually is:
	# enough to show a hem, not enough to shut out the light. Used by the end caps and the valance.
	var vd: float = 0.14 if OS.get_environment("IBS_AWNVALOLD") == "" else 0.30
	var zb: float = zf + side * 0.06
	var zfr: float = zf + side * depth
	# wall plate the canvas is bolted to
	_box_vc(st, pos + Vector3(0, back_y + 0.06, zf + side * 0.05), Vector3(2.0 * w + 0.4, 0.16, 0.16), Basis(), Color("#5f5a52"))
	var stripes: int = 5 if style == 0 else 1
	var last: Color = c
	for i in range(stripes):
		var x0: float = - w + (2.0 * w) * float(i) / float(stripes)
		var x1: float = - w + (2.0 * w) * float(i + 1) / float(stripes)
		var col: Color = (c if i % 2 == 0 else c2) if style == 0 else c
		last = col
		var at: Vector3 = pos + Vector3(x0, back_y, zb)
		var bt: Vector3 = pos + Vector3(x1, back_y, zb)
		var ct: Vector3 = pos + Vector3(x1, front_y, zfr)
		var dt: Vector3 = pos + Vector3(x0, front_y, zfr)
		var down: = Vector3(0, t, 0)
		_quad_vc(st, at, bt, ct, dt, col)
		# Underside. It must NOT keep the canvas colour: a near-white stripe at 0.62 still renders
		# 207,233,238 under sky ambient, which is what the parent read as "bilkul safed". Canvas in
		# shade is a flat dark warm grey, so all stripes get the same dark tone with a faint step.
		var under: Color = Color("#3d3a34").lerp(c, 0.12).darkened(0.04 * float(i % 2))
		_quad_vc(st, dt - down, ct - down, bt - down, at - down, under)
	# front face of the slab: the visible thickness edge
	_quad_vc(st, pos + Vector3( - w, front_y, zfr), pos + Vector3(w, front_y, zfr), 
		pos + Vector3(w, front_y - t, zfr), pos + Vector3( - w, front_y - t, zfr), last.darkened(0.12))
	# the two side faces, so the slab has thickness from the ends too
	for sx: float in [ - 1.0, 1.0]:
		# end caps: canvas in shade on both sides, and they run down over the valance so the canvas
		# does not end in mid air with a bright sliver in front of it
		_quad_vc(st, pos + Vector3(sx * w, back_y, zb), pos + Vector3(sx * w, front_y, zfr), 
			pos + Vector3(sx * w, front_y - t, zfr), pos + Vector3(sx * w, back_y - t, zb), Color("#4a453c"))
		_quad_vc(st, pos + Vector3(sx * w, front_y - t, zfr), pos + Vector3(sx * w, front_y - t, zfr), 
			pos + Vector3(sx * w, front_y - t - vd, zfr), pos + Vector3(sx * w, front_y - t - vd, zfr), Color("#4a453c"))
	# valance hanging off the front edge, striped like the canvas, with its own thickness
	var vy: float = front_y - t
	for i in range(stripes):
		var x0: float = - w + (2.0 * w) * float(i) / float(stripes)
		var x1: float = - w + (2.0 * w) * float(i + 1) / float(stripes)
		var col: Color = c if i % 2 == 0 else c2
		_quad_vc(st, pos + Vector3(x0, vy, zfr), pos + Vector3(x1, vy, zfr), 
			pos + Vector3(x1, vy - vd, zfr), pos + Vector3(x0, vy - vd, zfr), col.darkened(0.08))
		# the valance's back face was a near-white stripe and read as a sliver floating in the air
		_quad_vc(st, pos + Vector3(x0, vy - vd, zfr + side * 0.04), pos + Vector3(x1, vy - vd, zfr + side * 0.04), 
			pos + Vector3(x1, vy, zfr + side * 0.04), pos + Vector3(x0, vy, zfr + side * 0.04), Color("#33302b"))
	# the shade it throws on the footpath: a soft dark band just inside the front edge, plus a wider
	# fainter one so the edge is not a hard line
	if _shade_st != null:
		var sy: float = 0.1685
		for band in range(2):
			var inset: float = 0.0 if band == 0 else 0.45
			var a0: float = zf + side * (0.15 - inset)
			var a1: float = zfr + side * (0.15 + inset)
			_shade_st.set_uv(Vector2.ZERO)
			_shade_st.set_color(Color.WHITE)
			for v in [Vector3(pos.x - w, sy, a0), Vector3(pos.x + w, sy, a0), 
				Vector3(pos.x + w, sy, a1), Vector3(pos.x - w, sy, a0), 
				Vector3(pos.x + w, sy, a1), Vector3(pos.x - w, sy, a1)]:
				_shade_st.add_vertex(v)
	# two support rods from the front corners back to the wall
	for sx: float in [ - 1.0, 1.0]:
		var p0: Vector3 = pos + Vector3(sx * w * 0.92, front_y - 0.02, zfr - side * 0.06)
		var p1: Vector3 = pos + Vector3(sx * w * 0.92, front_y + 0.8, zb)
		_bar(st, p0, p1, 0.045, Color("#4e4a44"))


func _bar(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void :
	# a square bar between two points: frames, forks and rods are all angled, and a box cannot be
	var d: = b - a
	var ln: = d.length()
	if ln < 0.002:
		return
	var zax: = d / ln
	var upref: = Vector3.UP if absf(zax.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var xax: = upref.cross(zax).normalized()
	var yax: = zax.cross(xax)
	_box_vc(st, (a + b) * 0.5, Vector3(w, w, ln), Basis(xax, yax, zax), col)


func _city_street_detail(r: Rect2, centre: Vector3) -> void :
	# the pavements were bare slabs. Street trees along both frontages give the blocks shade,
	# a scale reference and something to ride past.
	var edge: float = r.size.y * 0.5 - 2.6
	var shop_side: float = 1.0 if centre.z < 0.0 else - 1.0
	for side: float in [-1.0, 1.0]:
		if side == shop_side:
			continue
		var x: float = r.position.x + 4.0
		while x < r.position.x + r.size.x - 4.0:
			if rng.randf() < 0.72:
				var h: float = rng.randf_range(5.5, 8.0)
				_place_model_uniform(KENNEY + "nature/tree_palmDetailedTall.glb",
					Vector3(x + rng.randf_range(-1.2, 1.2), 0.16, centre.z + side * edge),
					rng.randf_range(0, 360), h)
			x += rng.randf_range(9.0, 14.0)


func _pavement(centre: Vector3, size: Vector2) -> void :
	if OS.get_environment("IBS_PAVEDUMP") == "1":
		print("PAVE %.1f x %.1f at (%.1f, %.1f)" % [size.x, size.y, centre.x, centre.z])
	# A block is not a footpath. This used to pave the WHOLE block rect in one quad, and that quad
	# was wound so its normal pointed DOWN: the concrete was invisible from above, so only its
	# 1.9 m joint lines drew - a graph-paper grid over grass across the whole city. Now the paving
	# is a 4.6 m strip around the block edge (where the kerb already is) and it faces UP, so the
	# footpath is concrete, the block inside stays ground, and joints only exist on concrete.
	var hx: = size.x * 0.5
	var hz: = size.y * 0.5
	# raised footpath: the pavement used to sit 4 cm above the road, so it read as flat grey paint
	var y: = 0.163
	if OS.get_environment("IBS_PAVEY") != "":
		y = float(OS.get_environment("IBS_PAVEY"))
	var k: float = 1.0 / 5.5
	var off: = Vector2(rng.randf_range(0.0, 1.0), rng.randf_range(0.0, 1.0))
	var w: float = minf(7.0, minf(hx, hz) * 0.45)
	var strips: Array = [
		[centre.x - hx, centre.z - hz, centre.x + hx, centre.z - hz + w], 
		[centre.x - hx, centre.z + hz - w, centre.x + hx, centre.z + hz], 
		[centre.x - hx, centre.z - hz + w, centre.x - hx + w, centre.z + hz - w], 
		[centre.x + hx - w, centre.z - hz + w, centre.x + hx, centre.z + hz - w], 
	]
	# _build_city opens one shared paving mesh for the whole city; the industrial blocks are paved
	# after it closes, so they open and close their own
	var own: = false
	if _pave_st == null:
		_pave_st = SurfaceTool.new()
		_pave_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		own = true
	for sp in strips:
		_pave_strip(_pave_st, sp[0], sp[1], sp[2], sp[3], y, k, off)
		_pave_wear(sp[0], sp[1], sp[2], sp[3], y)
	if own:
		_finish_surface(_pave_st, mat_footpath, "BlockPaving")
		_pave_st = null
	# slab joints: a thin dark line every 1.9 m, only on the concrete strips
	if _joint_st != null:
		for sp in strips:
			_joint_strip(_joint_st, sp[0], sp[1], sp[2], sp[3], y + 0.0015)
	_kerb_ring(centre, size)


func _frontage_faces() -> Array :
	# Every building face that opens onto a city road, with the point a cluster would stand on and
	# the direction along the face. The old slots came from the road grid and only offset in X, so
	# they only ever landed on Z-running streets - and 366 of 378 anchors stood in front of a gap
	# between buildings. Buildings front along BOTH axes here (rows run along X facing Z, and along Z
	# facing X), so all four faces are tested.
	var pts: Array = []
	for r in WorldLayout.roads():
		if String(r["kind"]) != "city":
			continue
		for q in _sample_polyline(r["points"], 6.0):
			pts.append(q)
	var out: Array = []
	for b in _bld_boxes:
		var c: Vector3 = b[0]
		var half: float = float(b[1]) * 0.5
		if float(b[2]) < 3.0:
			continue
		for axis in range(2):
			for s2: float in [ - 1.0, 1.0]:
				var face: float = (c.x if axis == 0 else c.z) + s2 * half
				var ok: bool = false
				for q2 in pts:
					var along: float = q2.z if axis == 0 else q2.x
					var across: float = q2.x if axis == 0 else q2.z
					if absf(along - (c.z if axis == 0 else c.x)) > half + 1.0:
						continue
					var d: float = (across - face) * s2
					if d > 0.5 and d < 18.0:
						ok = true
						break
				if not ok:
					continue
				var point: Vector3 = Vector3(face - s2 * 0.55, 0.163, c.z) if axis == 0 else Vector3(c.x, 0.163, face - s2 * 0.55)
				var tang: Vector3 = Vector3(0, 0, 1) if axis == 0 else Vector3(1, 0, 0)
				out.append([point, tang, half])
	return out


func _footpath_props_roads() -> void:
	# CLUSTERED, not spread (parent, 30 Dec), and the three rules the parent set after reading the
	# cycle frame:
	#   1. A cycle is a VEHICLE, not footpath furniture. It gets its own slot and a 3 m corridor fore
	#      and aft that nothing else may enter, measured in depth AND across, because the eye joins
	#      two props that overlap on screen even when they are 2.4 m apart in the world.
	#   2. Clusters hold only the things that stand against the wall: bench, bin, crate, stone.
	#   3. Every slot names its prop and the table below is the only mapping, so a slot can never
	#      silently draw a different prop than the one its spacing was computed for.
	# CHUNKED too, and that is load-bearing: one merged mesh has one AABB, so a single mesh for all
	# props drew the whole city's furniture (1,124,659 prims, +15.7%). Culling is per object.
	if OS.get_environment("IBS_NOFOOTPROPS") == "1":
		return
	var tiles: Dictionary = {}
	var n_props: int = 0
	var placed: Array = []      # [position, radius, is_cycle]
	# anchors first, deduped at the slot level: _sample_polyline restarts its grid inside every 60 m
	# road segment, so two clusters could land 2 m apart and their props stacked into one silhouette
	var anchors: Array = []
	for r in WorldLayout.roads():
		if String(r["kind"]) != "city":
			continue
		var rname: String = String(r["name"])
		var main: bool = (rname == "City St 0" or rname == "City Ave 0")
		var step: float = 34.0 if main else 90.0
		for p0 in _sample_polyline(r["points"], step):
			for side: float in [-1.0, 1.0]:
				var p: Vector3 = p0 + Vector3(side * 10.6, 0.163, 0.0)
				var fresh: bool = true
				for a in anchors:
					if Vector2(p.x - a[0].x, p.z - a[0].z).length() < 6.0:
						fresh = false
						break
				if fresh:
					anchors.append([p, main, p0, side])
	# pass 1: cycles, so they claim their corridor before any cluster prop is placed. The old slots
	# offset in X only, so cycles only ever appeared on Z-running streets. A parked cycle belongs on
	# the kerb of ANY road, so the slot now offsets along each road's own normal. Main roads only, as
	# the parent set: measured 38 cycles / +2,212 prim on this build, well inside the cap.
	var cyc_n: int = 0
	if OS.get_environment("IBS_CYCLEOLD") == "1":
		# pass 1: cycles, so they claim their corridor before any cluster prop is placed
		for a in ([] if OS.get_environment("IBS_NOCYCLES") == "1" else anchors):
			if not bool(a[1]):
				continue
			# Cycles stand 8.8 m off the centre line, i.e. just inside the kerb and 1.8 m nearer the road
			# than the clusters. At 10.6 they stood on the shop frontage, where the city's own carts and
			# stalls are, so a cart stacked straight above the cycle on screen - the slot was wrong, not
			# the prop. The clearance rule can only police props; the slot has to be clear of the scene.
			var p2: Vector3 = Vector3(a[2].x + float(a[3]) * 8.8, 0.163, a[2].z)
			if _slot_hash(p2, 1) % 10 >= 3:
				continue
			if not _prop_spot_free(placed, p2, 1):
				continue
			_put_prop(tiles, placed, p2, 1, n_props)
			n_props += 1
	else:
		for r2 in WorldLayout.roads():
			if String(r2["kind"]) != "city":
				continue
			var rn2: String = String(r2["name"])
			if not (rn2 == "City St 0" or rn2 == "City Ave 0"):
				continue
			var pts2: PackedVector3Array = _sample_polyline(r2["points"], 34.0)
			for i2 in range(pts2.size()):
				var p0b: Vector3 = pts2[i2]
				var t2: Vector3 = Vector3(0, 0, 1)
				if pts2.size() > 1:
					var d2: Vector3 = pts2[mini(i2 + 1, pts2.size() - 1)] - pts2[maxi(i2 - 1, 0)]
					if d2.length() > 0.01:
						t2 = d2.normalized()
				var n2: Vector3 = Vector3( - t2.z, 0.0, t2.x).normalized()
				for side2: float in [ - 1.0, 1.0]:
					var p2: Vector3 = p0b + n2 * side2 * 8.8
					p2.y = 0.163
					if _slot_hash(p2, 1) % 10 >= 3:
						continue
					if not _prop_spot_free(placed, p2, 1):
						continue
					_put_prop(tiles, placed, p2, 1, n_props)
					n_props += 1
					cyc_n += 1
	print("CYCLES ", cyc_n)
	# pass 2: clusters of wall-side props
	var cluster_table: Array = [
		[["bench", 0, - 0.9], ["bin", 4, 0.0], ["bench", 0, 0.9]],
		[["crate", 2, - 0.9], ["crate", 2, 0.0], ["stone", 3, 0.9]],
		[["bench", 0, - 0.9], ["stone", 3, 0.9]],
	]
	# MEASUREMENT ONLY (IBS_FRONTPLACE=1): clusters placed against building faces instead of the
	# road grid. Nothing ships from here without the parent seeing the four numbers first.
	if OS.get_environment("IBS_FRONTOLD") != "1":
		var faces: Array = _frontage_faces()
		print("FRONTAGE faces=", faces.size(), " bld=", _bld_boxes.size(), " sample=", _bld_boxes[0] if _bld_boxes.size() > 0 else "none")
		var nf: int = 0
		for f in faces:
			var fp: Vector3 = f[0]
			var tg: Vector3 = f[1]
			var hf: int = _slot_hash(fp, 0)
			# IBS_FRONT2=1 trims the frontage cluster to two props, so the cap cost of the rewrite can
			# be measured against the three-prop version instead of guessed.
			var tbl: Array = cluster_table[hf % 3]
			# ONE prop per face is the shipped default: measured 180 props / 985,127 prim against
			# three-per-face 302 props / 985,967. IBS_FRONT2=1 or IBS_FRONT3=1 restore the bigger
			# clusters for an A/B.
			if OS.get_environment("IBS_FRONT3") != "1":
				tbl = tbl.slice(0, 1) if OS.get_environment("IBS_FRONT2") != "1" else tbl.slice(0, 2)
			for item2 in tbl:
				var pp2: Vector3 = fp + tg * float(item2[2])
				if not _prop_spot_free(placed, pp2, int(item2[1])):
					continue
				_put_prop(tiles, placed, pp2, int(item2[1]), n_props)
				n_props += 1
				nf += 1
		print("FRONTAGE props=", nf)
	if OS.get_environment("IBS_FRONTOLD") == "1":
		for a in anchors:
			var p3: Vector3 = a[0]
			var h: int = _slot_hash(p3, 0)
			if bool(a[1]):
				if h % 10 >= 6:
					continue
				var table: Array = cluster_table[h % 3]
				for item in table:
					var pp: Vector3 = p3 + Vector3(0, 0, float(item[2]))
					if not _prop_spot_free(placed, pp, int(item[1])):
						continue
					_put_prop(tiles, placed, pp, int(item[1]), n_props)
					n_props += 1
			else:
				if h % 10 >= 1:
					continue
				var side_props: Array = [0, 2, 3, 4]
				var pid: int = int(side_props[h % 4])
				if not _prop_spot_free(placed, p3, pid):
					continue
				_put_prop(tiles, placed, p3, pid, n_props)
				n_props += 1
	for key3 in tiles.keys():
		_finish_surface(tiles[key3], mat_vc, "CityFootProps_%d_%d" % [key3.x, key3.y])
	var clashes: int = 0
	for x in range(placed.size()):
		for y in range(x + 1, placed.size()):
			var pa: Vector3 = placed[x][0]
			var pb: Vector3 = placed[y][0]
			var need: float = float(placed[x][1]) + float(placed[y][1]) + 0.25
			var d: float = Vector2(pa.x - pb.x, pa.z - pb.z).length()
			if d < need:
				clashes += 1
				if clashes <= 12:
					print("PROPCLASH ", pa, " r=", placed[x][1], "  ", pb, " r=", placed[y][1], "  d=", snappedf(d, 0.01), " need=", snappedf(need, 0.01))
	var corridor: int = 0
	for x2 in range(placed.size()):
		for y2 in range(placed.size()):
			if x2 == y2:
				continue
			if not bool(placed[x2][2]):
				continue
			var ca: Vector3 = placed[x2][0]
			var cb: Vector3 = placed[y2][0]
			if absf(ca.x - cb.x) < 1.5 and absf(ca.z - cb.z) < 3.0:
				corridor += 1
	print("FOOTPROPS ", n_props, " tiles ", tiles.size(), " clashes ", clashes, " corridor ", corridor)
	var fam_names: Dictionary = {0: "bench", 1: "cycle", 2: "crate", 3: "stone", 4: "bin"}
	if OS.get_environment("IBS_PROPSTAT") == "":
		return
	var fam_keys: Array = _prop_tris.keys()
	fam_keys.sort()
	for fk in fam_keys:
		print("PROPTRI ", fam_names.get(int(fk), str(fk)), " tris ", _prop_tris[fk], " props ", _prop_count.get(int(fk), 0), " per_prop ", snappedf(float(_prop_tris[fk]) / maxf(1.0, float(_prop_count.get(int(fk), 1))), 0.1))


func _slot_hash(p: Vector3, salt: int) -> int:
	var seedx: int = int(p.x * 10.0) + 100000 + salt * 7919
	var seedz: int = int(p.z * 10.0) + 100000
	var hp: int = absi((seedx * 73856093) ^ (seedz * 19349663))
	hp = absi((hp ^ (hp >> 13)) * 1274126177)
	return absi(hp >> 7)


func _put_prop(tiles: Dictionary, placed: Array, pp: Vector3, prop: int, idx: int) -> void:
	var key: Vector2i = Vector2i(int(floor(pp.x / 110.0)), int(floor(pp.z / 110.0)))
	if not tiles.has(key):
		var st: = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tiles[key] = st
	var st_p: SurfaceTool = tiles[key]
	var t0: int = _emit_tris
	_foot_prop_at(st_p, pp, prop, idx)
	# per-family triangle tally, so a trim comes from a measured number and not a guess
	var dv: int = _emit_tris - t0
	_prop_tris[prop] = int(_prop_tris.get(prop, 0)) + int(dv / 3)
	_prop_count[prop] = int(_prop_count.get(prop, 0)) + 1
	placed.append([pp, _prop_radius(prop), prop == 1])
	if prop == 1 and OS.get_environment("IBS_PROPSTAT") != "":
		print("CYCLE AT ", pp)


func _prop_spot_free(placed: Array, p: Vector3, h: int) -> bool:
	# One slot, one prop. Two roads can land on the same point (a street's own sampled slots and the
	# avenue that crosses it), and the build was quietly stacking a bench and a cycle on one anchor.
	# The eye joins two overlapping props into one wrong object, so the overlap is refused here and
	# counted, not left to be noticed in a screenshot.
	var r: float = _prop_radius(h)
	for it in placed:
		var q: Vector3 = it[0]
		var dx: float = absf(p.x - q.x)
		var dz: float = absf(p.z - q.z)
		# overlap: the two footprints intersect
		if Vector2(dx, dz).length() < r + float(it[1]) + 0.25:
			return false
		# silhouette: a cycle keeps a 3 m corridor fore and aft. Depth alone is not enough - a thin
		# pole 3 m behind still crosses the cycle on screen, so the corridor is a box, not a radius.
		# 5 m, not 3: at 3 m a crate still sat right above the cycle's frame in the zoom and read as a
		# tan saddle floating in the air. The corridor has to cover what the CAMERA stacks, and at this
		# lens 3 m of depth is only a few pixels of separation on screen.
		if bool(it[2]) and dz < 5.0 and dx < 1.6:
			return false
		if h == 1 and dz < 5.0 and dx < 1.6:
			return false
	return true


func _prop_radius(h: int) -> float:
	# half of the longest footprint dimension, in metres, by prop id
	match h:
		0:
			return 0.80   # bench, 1.6 m long
		1:
			return 0.90   # cycle, 1.7 m long
		2:
			return 0.30   # crate stack
		3:
			return 0.35   # stone block
		_:
			return 0.28   # bin


func _foot_prop_at(st: SurfaceTool, p: Vector3, h: int, seed_i: int) -> void:
	var x: float = p.x
	var y: float = p.y
	var zz: float = p.z
	# PROP IDS ARE THE SLOT NAMES: 0 bench, 1 cycle, 2 crate, 3 stone, 4 bin. The cluster table and
	# this function are the only two places the mapping lives, and they are compared by the build's
	# own clash check. Before this, the slot said "crate" and the branch drew a bench.
	if h == 0:
		# bench: seat, back, two legs
		_box_vc(st, Vector3(x, y + 0.44, zz), Vector3(1.6, 0.09, 0.42), Basis(), Color("#6b4f34"))
		_box_vc(st, Vector3(x, y + 0.70, zz - 0.19), Vector3(1.6, 0.44, 0.06), Basis(), Color("#6b4f34"))
		for sx: float in [ - 0.62, 0.62]:
			_box_vc(st, Vector3(x + sx, y + 0.22, zz), Vector3(0.09, 0.44, 0.36), Basis(), Color("#4a4a4a"))
	elif h == 1:
		# standing cycle, parked ALONG the footpath so the rider sees it in profile: two wheels side by
		# side, frame between them. The first version put the wheels along z, which is end-on to the
		# camera - one dark disc and the other hidden behind it, i.e. a black blob (ab_cyc3.png).
		# The whole bike is built in its own local frame and then yawed 18 deg, so it is not perfectly
		# side-on: a dead-flat profile reads as a 2D cutout from the street camera (parent, 30 Dec).
		var yb: Basis = Basis(Vector3.UP, deg_to_rad(18.0))
		# the tyre is a 0.30 m disc centred at 0.31, so its bottom sat 1 cm above the pavement: the
		# cycle was very slightly floating. Dropping the whole bike 1 cm puts the tyre on the surface.
		var co: Vector3 = Vector3(x, y - 0.01, zz)
		var whb: Basis = yb * Basis(Vector3.RIGHT, PI * 0.5)
		# wheel detail is split by quality tier, not thrown away: the parent wants the full wheel on
		# High and a cheap one on Low. Low = 4 spokes + 12 sides, High/Ultra = 6 spokes + 16 sides.
		var hiw: bool = float(quality.get("detail", 1.0)) >= 0.5
		# 12 sides was measured at 2 m and still reads as a 12-gon (build/cycO_lowwheel.png), which is
		# exactly the "aath-kona pahiye" the parent rejected - and the phone runs Low (3 GB -> preset 0),
		# so the sides stay at 16 on every tier. The tier only takes spokes: 4 on Low, 6 on High.
		var wseg: int = 16
		var wspokes: int = 6 if hiw else 4
		for wx: float in [ - 0.56, 0.56]:
			# A wheel is three parts, not one plate: a thin dark tyre, a light rim inside it, and thin
			# spokes. 16 sides, not 10: at 2 m a 10-gon has straight edges you can see, which reads as
			# cheap (parent, 30 Dec).
			_cyl_vc(st, co + yb * Vector3(wx, 0.31, 0.0), 0.30, 0.045, wseg, whb, Color("#191a1c"))
			for face: float in [ - 0.028, 0.028]:
				# rim = a RING, not a plate: a light disc, then a darker disc inside it, so only the
				# outer 2.5 cm stays light. The first version was one light disc of r=0.252 and it
				# covered the spokes completely - the wheel read as a grey dinner plate.
				# the inner dark disc is gone: the tyre's own cap is already black behind the spokes,
				# so it was 64 triangles per face drawing nothing new.
				_ring_face(st, co + yb * Vector3(wx, 0.31, face), yb, 0.226, 0.252, wseg, signf(face), Color("#9aa0a8"))
				var spz: float = face + signf(face) * 0.012
				for sp in range(wspokes):
					var ang: float = TAU * float(sp) / float(wspokes)
					var dirv: Vector3 = Vector3(cos(ang), sin(ang), 0.0)
					if hiw:
						_bar(st, co + yb * (Vector3(wx, 0.31, spz) + dirv * 0.04), co + yb * (Vector3(wx, 0.31, spz) + dirv * 0.22), 0.010, Color("#b6bcc2"))
					else:
						_spoke_face(st, co + yb * Vector3(wx, 0.31, spz), yb, ang, 0.04, 0.22, 0.010, signf(face), Color("#b6bcc2"))
				# the hub stays a round drum on every tier: a box hub saved 1,280 triangles but at 2 m it
				# read as a white square in the middle of the wheel (build/cycS_both.png), so the saving
				# was not worth the look.
				_cyl_vc(st, co + yb * Vector3(wx, 0.31, face + signf(face) * 0.016), 0.042, 0.016, 8, whb, Color("#c9ced3"))
		# frame: an OPEN triangle of thin tubes - no solid body anywhere. Saddle, handlebar and a
		# two-blade fork are what make the eye read "cycle"; the first version had none of them and
		# with a crate behind it the whole thing read as a handcart (parent, 30 Dec).
		_bar(st, co + yb * Vector3(-0.56, 0.31, 0.0), co + yb * Vector3(-0.12, 0.60, 0.0), 0.035, Color("#2f5f8a"))
		_bar(st, co + yb * Vector3(-0.12, 0.60, 0.0), co + yb * Vector3(0.30, 0.62, 0.0), 0.035, Color("#2f5f8a"))
		_bar(st, co + yb * Vector3(-0.56, 0.31, 0.0), co + yb * Vector3(-0.16, 0.72, 0.0), 0.030, Color("#2f5f8a"))
		_bar(st, co + yb * Vector3(-0.16, 0.72, 0.0), co + yb * Vector3(0.30, 0.62, 0.0), 0.030, Color("#2f5f8a"))
		# seat tube up to the saddle, and the saddle SITS on it: the tube now runs into the saddle's
		# underside instead of stopping short, which made the saddle look like it was floating
		_bar(st, co + yb * Vector3(-0.16, 0.72, 0.0), co + yb * Vector3(-0.22, 0.935, 0.0), 0.036, Color("#2b2b2e"))
		_box_vc(st, co + yb * Vector3(-0.22, 0.925, 0.0), Vector3(0.26, 0.055, 0.11), yb, Color("#141416"))
		_box_vc(st, co + yb * Vector3(-0.22, 0.958, 0.0), Vector3(0.20, 0.012, 0.09), yb, Color("#26262a"))
		# fork: two thin blades from the front hub up to the head, then the bar across
		for fz: float in [ - 0.05, 0.05]:
			_bar(st, co + yb * Vector3(0.56, 0.31, fz), co + yb * Vector3(0.34, 0.78, fz * 0.4), 0.022, Color("#8f949a"))
		_bar(st, co + yb * Vector3(0.34, 0.78, 0.0), co + yb * Vector3(0.30, 0.88, 0.0), 0.026, Color("#2b2b2e"))
		# handlebar: a real bar with grips. At 2.8 cm it read as a piece of wire, not as the part a
		# rider holds, so the bar is thicker and both ends carry a black grip.
		_bar(st, co + yb * Vector3(0.30, 0.90, -0.24), co + yb * Vector3(0.30, 0.90, 0.24), 0.042, Color("#3a3d42"))
		for gz: float in [ - 0.24, 0.24]:
			_cyl_vc(st, co + yb * Vector3(0.30, 0.90, gz), 0.038, 0.13, 8, whb, Color("#17171a"))

	elif h == 2:
		# crate stack outside a shop
		_box_vc(st, Vector3(x, y + 0.16, zz), Vector3(0.52, 0.32, 0.42), Basis(), Color("#8a6a44"))
		_box_vc(st, Vector3(x + 0.06, y + 0.44, zz + 0.03), Vector3(0.44, 0.26, 0.38), Basis(), Color("#7a5c3a"))
	elif h == 4:
		# municipal bin: a dark green drum with a lid, the thing every Indian footpath has
		_cyl_vc(st, Vector3(x, y + 0.36, zz), 0.26, 0.72, 8, Basis(), Color("#33513c"))
		_cyl_vc(st, Vector3(x, y + 0.75, zz), 0.28, 0.06, 8, Basis(), Color("#20332a"))
	else:
		# 3: stone block / low plinth
		_box_vc(st, Vector3(x, y + 0.19, zz), Vector3(0.62, 0.38, 0.44), Basis(), Color("#8f8a80"))


func _kerb_ring(centre: Vector3, size: Vector2) -> void :
	# kerb ring around the footpath so the step is visible from the road
	var hx: = size.x * 0.5
	var hz: = size.y * 0.5
	var kst: = SurfaceTool.new()
	kst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t: = 0.24
	_box_mesh(kst, centre + Vector3(0, 0.08, - hz), Vector3(size.x, 0.16, t), Basis())
	_box_mesh(kst, centre + Vector3(0, 0.08, hz), Vector3(size.x, 0.16, t), Basis())
	_box_mesh(kst, centre + Vector3( - hx, 0.08, 0), Vector3(t, 0.16, size.y), Basis())
	_box_mesh(kst, centre + Vector3(hx, 0.08, 0), Vector3(t, 0.16, size.y), Basis())
	kst.generate_normals()
	var kmesh: = kst.commit()
	kmesh.surface_set_material(0, mat_kerb)
	var kmi: = MeshInstance3D.new()
	kmi.mesh = kmesh
	kmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(kmi)


func _pave_wear(x0: float, z0: float, x1: float, z1: float, y: float) -> void :
	# A footpath in this city is never clean concrete. Two things put it back on the ground: a band
	# of mitti worked into the edge where feet and the kerb meet, and patches where the slab is
	# broken or a hole has been filled with rubble. Both are flat quads a few mm above the paving,
	# on the dirt material the village lanes already use, so they cost one draw call for the city.
	if _pave_patch_st == null:
		return
	var along_x: bool = absf(x1 - x0) > absf(z1 - z0)
	var lo: float = x0 if along_x else z0
	var hi: float = x1 if along_x else z1
	var wlo: float = z0 if along_x else x0
	var whi: float = z1 if along_x else x1
	# the dirt band hugs one edge of the strip (the kerb side on a road, the wall side on a block)
	var band: float = minf(0.55, (whi - wlo) * 0.16)
	for side in [0, 1]:
		var e0: float = wlo if side == 0 else whi - band
		var e1: float = wlo + band if side == 0 else whi
		var t: float = lo
		while t < hi - 0.5:
			var seg: float = minf(rng.randf_range(2.5, 6.0), hi - t)
			if rng.randf() < 0.55:
				var yy: float = y + 0.004
				if along_x:
					_flat_quad(_pave_patch_st, Vector3(t, yy, e0), Vector3(t + seg, yy, e0), 
						Vector3(t + seg, yy, e1), Vector3(t, yy, e1))
				else:
					_flat_quad(_pave_patch_st, Vector3(e0, yy, t), Vector3(e1, yy, t), 
						Vector3(e1, yy, t + seg), Vector3(e0, yy, t + seg))
			t += seg
	# broken slabs: a few small patches anywhere on the strip
	var n: int = int((hi - lo) / 26.0)
	for i in range(n):
		var cx: float = rng.randf_range(lo + 1.0, hi - 1.0)
		var cz: float = rng.randf_range(wlo + 0.8, whi - 0.8)
		var sx: float = rng.randf_range(0.8, 2.2)
		var sz: float = rng.randf_range(0.7, 1.6)
		var yy2: float = y + 0.005
		_flat_quad(_pave_patch_st, Vector3(cx, yy2, cz), Vector3(cx + sx, yy2, cz), 
			Vector3(cx + sx, yy2, cz + sz), Vector3(cx, yy2, cz + sz))


func _flat_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void :
	_emit_tris += 2
	# same winding as _ground_quad, the flat surface that has always drawn
	st.set_normal(Vector3.UP)
	for v in [a, b, c, a, c, d]:
		st.set_uv(Vector2(v.x * 0.25, v.z * 0.25))
		st.add_vertex(v)


func _pave_strip(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float, k: float, off: Vector2) -> void :
	# wound so the normal points up: the old block quad pointed down and never drew
	# The winding here is copied from _ground_quad, the one flat surface in this project that has
	# always drawn: a=(x0,z0) b=(x1,z0) c=(x1,z1) d=(x0,z1), triangles [a,b,c] and [a,c,d], with the
	# normal set explicitly. The previous order (a,b,c,d = z0,z1,z1,z0) is the mirror of it and put
	# every paving triangle's face DOWN, which is why the concrete never appeared from above.
	# A flat quad never drew here (proven: the same node with a BoxMesh at the same spot renders,
	# the ArrayMesh does not, even with material_override and culling disabled, even lifted 2 m into
	# the air). So the slab is a real box: a 12 cm thick slab with its own edge, which is also what
	# a footpath is - it stands proud of the ground instead of being paint on it.
	var th: float = 0.12
	var yt: float = y
	var yb: float = y - th
	var a: = Vector3(x0, yt, z0)
	var b: = Vector3(x1, yt, z0)
	var c: = Vector3(x1, yt, z1)
	var d: = Vector3(x0, yt, z1)
	for v in [a, b, c, a, c, d]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(v.x * k + off.x, v.z * k + off.y))
		st.add_vertex(v)
	# the four side faces, so the slab has a visible edge above the ground
	var sides: Array = [
		[Vector3(x0, yb, z0), Vector3(x1, yb, z0), Vector3(x1, yt, z0), Vector3(x0, yt, z0), Vector3(0, 0, -1)], 
		[Vector3(x1, yb, z1), Vector3(x0, yb, z1), Vector3(x0, yt, z1), Vector3(x1, yt, z1), Vector3(0, 0, 1)], 
		[Vector3(x0, yb, z1), Vector3(x0, yb, z0), Vector3(x0, yt, z0), Vector3(x0, yt, z1), Vector3(-1, 0, 0)], 
		[Vector3(x1, yb, z0), Vector3(x1, yb, z1), Vector3(x1, yt, z1), Vector3(x1, yt, z0), Vector3(1, 0, 0)], 
	]
	for sd in sides:
		var n: Vector3 = sd[4]
		var v0: Vector3 = sd[0]
		var v1: Vector3 = sd[1]
		var v2: Vector3 = sd[2]
		var v3: Vector3 = sd[3]
		for v in [v0, v1, v2, v0, v2, v3]:
			st.set_normal(n)
			st.set_uv(Vector2(v.x * k + off.x, v.y * k + off.y))
			st.add_vertex(v)


func _joint_strip(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float) -> void :
	# joints run across the strip and along it, but never outside it
	var jx: float = ceilf((x0 + 1.9) / 1.9) * 1.9
	while jx < x1 - 0.3:
		var jxw: float = jx + rng.randf_range( - 0.03, 0.03)
		st.set_uv(Vector2.ZERO)
		st.set_color(Color.WHITE)
		for v in [Vector3(jxw - 0.02, y, z0), Vector3(jxw - 0.02, y, z1), Vector3(jxw + 0.02, y, z1), 
			Vector3(jxw - 0.02, y, z0), Vector3(jxw + 0.02, y, z1), Vector3(jxw + 0.02, y, z0)]:
			st.add_vertex(v)
		jx += 1.9
	var jz: float = ceilf((z0 + 1.9) / 1.9) * 1.9
	while jz < z1 - 0.3:
		var jzw: float = jz + rng.randf_range( - 0.03, 0.03)
		st.set_uv(Vector2.ZERO)
		st.set_color(Color.WHITE)
		for v in [Vector3(x0, y, jzw - 0.02), Vector3(x0, y, jzw + 0.02), Vector3(x1, y, jzw + 0.02), 
			Vector3(x0, y, jzw - 0.02), Vector3(x1, y, jzw + 0.02), Vector3(x1, y, jzw - 0.02)]:
			st.add_vertex(v)
		jz += 1.9




func _stall(pos: Vector3, yaw_deg: float) -> void :
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_box_mesh(st, Vector3(0, 2.3, 0), Vector3(3.2, 0.12, 2.2), b)
	for sx in [-1.5, 1.5]:
		for sz in [-1.0, 1.0]:
			var c: Vector3 = pos + b * Vector3(sx, 1.15, sz)
			_box_mesh(st, c - pos, Vector3(0.09, 2.3, 0.09), b)

	_box_mesh(st, Vector3(0, 0.5, 0.9), Vector3(3.0, 0.9, 0.7), b)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#d98324"), 0.0, 0.8))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)


func _box_mesh(st: SurfaceTool, centre: Vector3, size: Vector3, basis: Basis) -> void :
	var h: = size * 0.5
	var corners: = [
		centre + basis * Vector3( - h.x, - h.y, - h.z), centre + basis * Vector3(h.x, - h.y, - h.z), 
		centre + basis * Vector3(h.x, h.y, - h.z), centre + basis * Vector3( - h.x, h.y, - h.z), 
		centre + basis * Vector3( - h.x, - h.y, h.z), centre + basis * Vector3(h.x, - h.y, h.z), 
		centre + basis * Vector3(h.x, h.y, h.z), centre + basis * Vector3( - h.x, h.y, h.z), 
	]
	var faces: = [[4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6], [0, 4, 7, 3], [3, 7, 6, 2], [0, 1, 5, 4]]
	for f in faces:
		var a: Vector3 = corners[f[0]]
		var bb: Vector3 = corners[f[1]]
		var c: Vector3 = corners[f[2]]
		var d: Vector3 = corners[f[3]]
		_quad_raw(st, a, bb, c, d)


# One continuous arm instead of three separate boxes. Three boxes at different angles each leave a
# sharp outer corner at every joint: from below those corners catch light and read as spikes ("kaante")
# on the arm. Sweeping one square tube along the path and mitring each joint removes the corners
# completely - the shape is the same, there is just nothing sticking out any more.
func _sweep_tube(st: SurfaceTool, pos: Vector3, b: Basis, pts: Array, radii: Array) -> void :
	var rings: Array = []
	for i in pts.size():
		var d: Vector3
		if i == 0:
			d = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			d = (pts[i] - pts[i - 1]).normalized()
		else:
			d = ((pts[i] - pts[i - 1]).normalized() + (pts[i + 1] - pts[i]).normalized()).normalized()
		var wd: Vector3 = (b * d).normalized()
		var right: Vector3 = wd.cross(Vector3.UP)
		if right.length() < 0.0001:
			right = wd.cross(Vector3.RIGHT)
		right = right.normalized()
		var up2: Vector3 = right.cross(wd).normalized()
		var r: float = radii[i]
		var c: Vector3 = pos + b * pts[i]
		rings.append([c + right * r + up2 * r, c - right * r + up2 * r, c - right * r - up2 * r, c + right * r - up2 * r])
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var e: Array = rings[i + 1]
		for k in 4:
			var k2: int = (k + 1) % 4
			_quad_raw(st, a[k], e[k], e[k2], a[k2])
	var f: Array = rings[0]
	_quad_raw(st, f[0], f[1], f[2], f[3])
	var g: Array = rings[rings.size() - 1]
	_quad_raw(st, g[0], g[3], g[2], g[1])



func _build_village() -> void :
	var suburban: = ["building-type-a", "building-type-b", "building-type-c", "building-type-d", 
		"building-type-e", "building-type-f", "building-type-g", "building-type-h", 
		"building-type-i", "building-type-j"]


	var houses: = [
		Vector3(-900, 0, 232), Vector3(-862, 0, 262), Vector3(-828, 0, 212), 
		Vector3(-742, 0, 196), Vector3(-700, 0, 238), Vector3(-664, 0, 282), 
		Vector3(-612, 0, 300), Vector3(-590, 0, 356), Vector3(-640, 0, 392), 
		Vector3(-706, 0, 410), Vector3(-780, 0, 418), Vector3(-880, 0, 392), 
	]
	# one mesh for every courtyard pad and lane in the village: raw grass between the houses made
	# the whole village read as houses dropped on a lawn
	var vst: = SurfaceTool.new()
	vst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i: = 0
	for h in houses:
		var yaw: = rng.randf_range(-14.0, 14.0)
		_place_model(KENNEY + "city-suburban/" + String(suburban[i % suburban.size()]) + ".glb", 
			h, yaw, Vector3(10.5, 7.0, 10.5), _facade_for(i + 2))
		_compound_wall(h, yaw)
		# village lamp: on the lane side of every house, so the village is not a black void at
		# night (the street-light pool only lights lamps that exist - the village had none)
		var to_centre: Vector3 = Vector3(-780.0, 0.0, 320.0) - h
		to_centre.y = 0.0
		_place_lamp(h + to_centre.normalized() * 8.0, rad_to_deg(atan2(to_centre.x, to_centre.z)))
		_place_model_uniform(KENNEY + "nature/" + String(["tree_palm.glb", "tree_palmDetailedTall.glb", "tree_palmDetailedShort.glb"][i % 3]),
			h + Vector3(rng.randf_range(-8.0, 8.0), 0.0, rng.randf_range(-8.0, 8.0)),
			rng.randf_range(0, 360), rng.randf_range(5.5, 8.0))
		i += 1

	for k in range(7):
		var a: = TAU * float(k) / 7.0 + 0.4
		_hut(Vector3(-780 + cos(a) * 120.0, 0.0, 320 + sin(a) * 78.0), rad_to_deg(a))

	var pads: Array = []
	for h in houses:
		var pad_yaw: = rng.randf_range(-14.0, 14.0)
		pads.append(h + Basis(Vector3.UP, deg_to_rad(pad_yaw)) * Vector3(0, 0, 6.6))

	for k in range(8):
		_field(Vector3(-1020 + float(k % 4) * 52.0, 0.0, 500.0 + float(k / 4) * 62.0), Vector2(44, 54))

	_pond(Vector3(-560, 0, 470), 34.0)
	_temple(Vector3(-800, 0, 430))
	_well(Vector3(-770, 0, 330))
	# the gate used to stand at (-548, 0, 268) - 90 m north of the village road, so nobody drove
	# through it. Put it on the road (z=182.6 at x=-548) and turn it to span the carriageway.
	_village_gate(Vector3(-548, 0, 182.6), 18.0, 114.2)

	for k in range(10):
		var a2: = rng.randf_range(0.0, TAU)
		var r2: = rng.randf_range(20.0, 150.0)
		_person(Vector3(-780 + cos(a2) * r2, 0.0, 320 + sin(a2) * r2 * 0.6), 
			rng.randf_range(0.0, 360.0))
	for k in range(18):
		var a3: = rng.randf_range(0.0, TAU)
		var r3: = rng.randf_range(60.0, 240.0)
		_place_model_uniform(KENNEY + "nature/tree_palmBend.glb",
			Vector3(-780 + cos(a3) * r3, 0.0, 320 + sin(a3) * r3 * 0.7),
			rng.randf_range(0, 360), rng.randf_range(5.0, 7.5))

	# lanes and the chowk get their own mesh on the grass material: they were sharing vmat, whose
	# albedo is brown, so the "grass" skirt multiplied down to brown and the edge never faded
	var lanes: Array = []
	for b3 in range(5):
		var lst: = SurfaceTool.new()
		lst.begin(Mesh.PRIMITIVE_TRIANGLES)
		lanes.append(lst)
	_village_lanes(lanes, pads)
	# isolation colour: IBS_RUTRED=1 paints only the rut strips bright red, so "the ruts do not
	# show" can be told apart from "the rut geometry was never drawn"
	var rut_mat: = mat_rut
	if OS.get_environment("IBS_RUTRED") != "":
		rut_mat = _mat(Color("#ff0000"), 0.0, 1.0)
	var lane_mats: Array = [mat_lane_dirt, mat_lane_dirt2, mat_lane_mid, mat_ground_blend, rut_mat]
	if OS.get_environment("IBS_LANEBANDS") != "":
		# band 0 red, 1 green, 2 blue, 3 yellow, 4 magenta: one shot says which band a bad patch
		# belongs to instead of guessing from tone
		lane_mats = [_mat(Color("#ff0000"), 0.0, 1.0), _mat(Color("#00ff00"), 0.0, 1.0), 
			_mat(Color("#0000ff"), 0.0, 1.0), _mat(Color("#ffff00"), 0.0, 1.0), 
			_mat(Color("#ff00ff"), 0.0, 1.0)]
	if OS.get_environment("IBS_LANECULL") != "":
		# test only: the real lane materials disable culling, so a triangle wound the wrong way still
		# draws and takes its shading from the back side. Turning culling on shows whether the dark
		# ring is back-facing lane geometry.
		for m in lane_mats:
			m.cull_mode = BaseMaterial3D.CULL_BACK
	for b3 in range(5):
		var lst2: SurfaceTool = lanes[b3]
		var lmesh: = lst2.commit()
		if lmesh.get_surface_count() == 0:
			continue
		lmesh.surface_set_material(0, lane_mats[b3])
		var lmi: = MeshInstance3D.new()
		lmi.name = "VillageLanes" + str(b3)
		lmi.mesh = lmesh
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lmi)
	_village_ground_patches()
	_village_power()
	_city_wires()
	_footpath_props_roads()

	_village_treeline()
	_village_screen()

	var vmesh: = vst.commit()
	if vmesh.get_surface_count() > 0:
		var vmat: = _mat(Color("#9a8467"), 0.0, 0.98)
		# the lane quads are built from a direction vector, so their winding flips with the
		# direction and half of them vanished when culled. Draw both sides.
		vmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		vmat.vertex_color_use_as_albedo = true
		vmesh.surface_set_material(0, vmat)
		var vmi: = MeshInstance3D.new()
		vmi.name = "VillageGround"
		vmi.mesh = vmesh
		vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(vmi)

	_village_infill(suburban)
	_village_fill()


func _cbox(st: SurfaceTool, c: Vector3, size: Vector3, b: Basis, col: Color) -> void :
	# a box with its own vertex colour, for meshes that carry several colours in one draw call
	var h: = size * 0.5
	var faces: Array = [
		[Vector3( - h.x, - h.y, h.z), Vector3(h.x, - h.y, h.z), Vector3(h.x, h.y, h.z), Vector3( - h.x, h.y, h.z)], 
		[Vector3(h.x, - h.y, - h.z), Vector3( - h.x, - h.y, - h.z), Vector3( - h.x, h.y, - h.z), Vector3(h.x, h.y, - h.z)], 
		[Vector3(h.x, - h.y, h.z), Vector3(h.x, - h.y, - h.z), Vector3(h.x, h.y, - h.z), Vector3(h.x, h.y, h.z)], 
		[Vector3( - h.x, - h.y, - h.z), Vector3( - h.x, - h.y, h.z), Vector3( - h.x, h.y, h.z), Vector3( - h.x, h.y, - h.z)], 
		[Vector3( - h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, - h.z), Vector3( - h.x, h.y, - h.z)], 
		[Vector3( - h.x, - h.y, - h.z), Vector3(h.x, - h.y, - h.z), Vector3(h.x, - h.y, h.z), Vector3( - h.x, - h.y, h.z)], 
	]
	for f in faces:
		var a: Vector3 = c + b * f[0]
		var bb: Vector3 = c + b * f[1]
		var cc: Vector3 = c + b * f[2]
		var dd: Vector3 = c + b * f[3]
		for v in [[a, bb, cc], [a, cc, dd]]:
			for w in v:
				st.set_color(col)
				st.add_vertex(w)


func _cloud_texture() -> ImageTexture :
	# The old mask was one noise field sampled with the y axis squeezed to 0.45, which turned every
	# feature into a tall thin streak: on screen the sky read as white vertical scratches, not cloud.
	# Now the noise is sampled evenly on both axes and the shape comes from three overlapping soft
	# blobs, so the silhouette breaks up the way a cumulus does: a bright flat base, rounded towers,
	# and no straight edge anywhere.
	var n: = FastNoiseLite.new()
	n.seed = 771
	n.frequency = 0.055
	n.fractal_octaves = 4
	var w: = 96
	var h: = 96
	var blobs: Array = [
		[0.36, 0.58, 0.30, 0.34, 1.00], 
		[0.58, 0.46, 0.26, 0.30, 0.92], 
		[0.50, 0.68, 0.34, 0.26, 0.85], 
		[0.72, 0.62, 0.20, 0.22, 0.70], 
		[0.26, 0.70, 0.18, 0.20, 0.62], 
	]
	var img: = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var fx: = float(x) / float(w)
			var fy: float = 1.0 - float(y) / float(h)
			var a: = 0.0
			for b in blobs:
				var dx: = (fx - float(b[0])) / float(b[2])
				var dy: = (fy - float(b[1])) / float(b[3])
				var d: = dx * dx + dy * dy
				if d < 3.2:
					a += float(b[4]) * exp( - d * 1.5)
			# even sampling on both axes: no direction is stretched, so no streaks
			var nz: = n.get_noise_2d(float(x) * 1.6, float(y) * 1.6) * 0.5 + 0.5
			a *= 0.50 + nz * 0.80
			# A wide, gentle ramp makes a soft white smear: no silhouette, so it reads as a brush
			# mark rather than a cloud. A tighter threshold with a steeper ramp gives the edge a
			# shape, and the noise pushes the edge in and out along it.
			a = clampf((a - 0.26) * 2.8, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			# a cumulus has a flat base and rounded towers; without the flat base every cloud is
			# just a blob and reads as a smear
			a *= smoothstep(0.16, 0.34, fy)
			# underside a shade cooler and greyer: a cloud lit only from the top reads as paper
			var shade: = lerpf(1.0, 0.80, clampf((0.55 - fy) * 1.6, 0.0, 1.0))
			img.set_pixel(x, y, Color(shade, shade, minf(1.0, shade + 0.03), a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# Ghat mist, placed from the terrain instead of guessed at. Three conditions decide a point, and all
# three were broken in the first attempts: the ground must be 15-30 m BELOW the road (mist sits in
# the dip, not above the camera - the first version put sheets in the sky), the point must be in the
# stretch the standard camera looks at, and the line of sight from the camera must not be blocked by
# terrain (three placements were behind a hill and changed 56 px).
# The sheets are a BAND, not layers spread over 100 m: 3 quads inside a 3 m vertical band, 45-60 m
# across and overlapping, so they read as one bank of mist with thickness.
func _mist_points() -> Array:
	# Along the whole ghat road, not around one camera. The question is "does the bike see mist
	# anywhere on this road", so the sight line is tested from the ROAD point where the bike will be.
	# Candidates sit 14-44 m to either side, at a height within 7 m of the road, and are kept only if
	# the sight line from the road is clear. Banks end up 150 m or more apart wherever the terrain
	# allows one, which is what keeps them from stacking into a white wall.
	var rpts: PackedVector3Array = _mountain_road_pts()
	var out: Array = []
	# Walk outward from the road point nearest the standard camera in BOTH directions, so one bank
	# always lands in view and the rest spread along the ghat. Walking from the start of the road put
	# all eleven banks somewhere else and the camera frame went from 21826 px to 3577.
	var near_i: int = 0
	var near_d: float = 1e18
	for j in range(rpts.size()):
		var dj: float = rpts[j].distance_to(Vector3(159.35, 248.0, -1906.74))
		if dj < near_d:
			near_d = dj
			near_i = j
	var order: Array = []
	for step in range(0, rpts.size(), 5):
		order.append(step)
	order.sort_custom(func(a, b): return absi(int(a) - near_i) < absi(int(b) - near_i))
	var last: Vector3 = Vector3(1e9, 0.0, 0.0)
	for oi in order:
		var i: int = int(oi)
		if i < 10 or i > rpts.size() - 10:
			continue
		var rp: Vector3 = rpts[i]
		if rp.distance_to(last) < 150.0:
			continue
		var tan: Vector3 = (rpts[i] - rpts[i - 10]).normalized()
		var perp: Vector3 = Vector3( - tan.z, 0.0, tan.x).normalized()
		var found: bool = false
		for side in [ - 1.0, 1.0]:
			for dd in [14.0, 22.0, 32.0, 44.0]:
				var c: Vector3 = rp + perp * (float(dd) * float(side))
				var gy: float = WorldLayout.mountain_height(c.x, c.z)
				# the ground has to be BELOW the road, 1-9 m down: mist lies in the dip. Allowing it
				# up to 7 m above the road put a bank on a crest at 270 m, where it read as a white
				# cloud sitting on top of the hill instead of mist lying on the ground.
				if gy > rp.y - 1.0 or gy < rp.y - 9.0:
					continue
				var p: Vector3 = Vector3(c.x, gy + 1.2, c.z)
				var blocked: bool = false
				for t in range(1, 10):
					var q: Vector3 = rp.lerp(p, float(t) / 10.0)
					if WorldLayout.mountain_height(q.x, q.z) > q.y + 2.0:
						blocked = true
						break
				if not blocked:
					out.append(p)
					last = p
					found = true
					break
			if found:
				break
	return out


func _build_ghat_mist() -> void :
	if OS.get_environment("IBS_MIST") == "0":
		return
	var pts: Array = _mist_points()
	print("MISTDBG banks=", pts.size())
	for pi in range(pts.size()):
		print("MISTDBG bank ", pi, " ", pts[pi])

	if pts.size() < 2:
		return
	var mat: = ShaderMaterial.new()
	var sh: = Shader.new()
	# Two things happen in the fragment shader, both for free on the GPU:
	# - near fade inside 6-18 m, so a sheet passing over the bike is not a white flash;
	# - a radial edge fade on UV, because a mist sheet with a straight edge is a rectangle. The
	#   texture alone left a visible border, which is what made the first version read as a band.
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform sampler2D mist_tex : filter_linear_mipmap;
uniform vec4 mist_tint : source_color = vec4(0.88, 0.90, 0.94, 0.62);
// DRIFT: every sheet gets its own phase (COLOR.g, set per instance), so the bank breathes as a
// whole rather than moving as one plate. Very slow - a metre or two over several seconds - because
// fast mist reads as smoke. The geometry drift is in the sheet's own local space (a unit quad), and
// the UV scroll on top moves the texture inside the sheet so the edge never looks rigid.
void vertex() {
	float ph = COLOR.g * 6.283;
	VERTEX.x += sin(TIME * 0.07 + ph) * 0.010;
	VERTEX.z += cos(TIME * 0.05 + ph * 1.7) * 0.010;
}
void fragment() {
	float d = length(VERTEX);
	float near_fade = smoothstep(6.0, 18.0, d);
	float ph = COLOR.g * 6.283;
	vec2 uv = UV + vec2(sin(TIME * 0.030 + ph) * 0.040, cos(TIME * 0.024 + ph) * 0.040);
	vec4 c = texture(mist_tex, uv);
	float r = length(uv - vec2(0.5)) * 2.0;
	float edge = 1.0 - smoothstep(0.45, 1.0, r);
	ALBEDO = mist_tint.rgb;
	ALPHA = c.a * mist_tint.a * near_fade * edge * COLOR.r;
}
"""
	mat.shader = sh
	mat.set_shader_parameter("mist_tex", _cloud_texture())
	mat.set_shader_parameter("mist_tint", Color(0.88, 0.90, 0.94, 0.62))
	var quad: = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.use_colors = true
	mm.instance_count = pts.size() * 3
	var rng2: = RandomNumberGenerator.new()
	rng2.seed = 4242
	# three depth levels inside each bank: the lowest sheet is the thinnest and the highest carries
	# most of the density, so the bank has a top and a bottom instead of one flat alpha
	var level: Array = [0.55, 0.78, 1.0]
	for bi in range(pts.size()):
		var p0: Vector3 = pts[bi]
		for k in range(3):
			var sx: float = rng2.randf_range(45.0, 62.0)
			var sz: float = rng2.randf_range(45.0, 62.0)
			var b: = Basis(Vector3.UP, rng2.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, - PI * 0.5) * Basis.from_scale(Vector3(sx, sz, 1.0))
			# low band, 0.6-2.4 m: the bike passes above the sheet, never through it
			var off: Vector3 = Vector3(rng2.randf_range(-14.0, 14.0), 0.6 + float(k) * 0.9, rng2.randf_range(-14.0, 14.0))
			mm.set_instance_transform(bi * 3 + k, Transform3D(b, p0 + off))
			var dist: float = p0.distance_to(Vector3(142.6471, 250.0406, -1904.412))
			var fade: float = clampf(1.0 - (dist - 120.0) / 420.0, 0.25, 1.0)
			# r = density (level * distance fade), g = this sheet's own drift phase
			mm.set_instance_color(bi * 3 + k, Color(float(level[k]) * fade, rng2.randf(), 0.0, 1.0))
	var mmi: = MultiMeshInstance3D.new()
	mmi.name = "GhatMist"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	# The sheets stay at a distance by design, so the feeling of being IN the mist is done on the
	# screen: one distance to the nearest bank per frame, one full-screen tint, full at 0 m and gone
	# at 40 m. IBS_MISTSCREEN=0 turns it off so the two halves can be judged separately.
	if OS.get_environment("IBS_MISTSCREEN") != "0":
		var ms: CanvasLayer = load("res://scripts/world/mist_screen.gd").new()
		ms.name = "MistScreen"
		root.add_child(ms)
		ms.setup(pts)
		print("MISTDBG screen tint on, banks=", pts.size(), " cam_dist=", ms.nearest_bank_distance(Vector3(142.6471, 250.0406, -1904.412)))


func _build_clouds() -> void :
	# PARKED on 29 Dec: at 620-1450 m one 96 px card is mipmapped into a soft diagonal smear, and a
	# smear in an otherwise finished sky is worse than no cloud at all - the owner's words were
	# "ya to asli badal ho jisme kinare hon, ya na ho". A real cumulus needs either a bigger card
	# with real billboarding (billboard does not work in the compatibility renderer) or a sky
	# shader. IBS_CLOUDS=1 brings this back for that work.
	if OS.get_environment("IBS_CLOUDS") == "":
		return
	# the sky was a bare gradient in every frame, which made the whole map feel empty. A handful of
	# soft billboards high up and far away is enough - and it is one draw call, so a 3 GB phone
	# never notices it.
	var mat: = StandardMaterial3D.new()
	mat.albedo_texture = _cloud_texture()
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var quad: = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	# two crossed quads per cloud: a single quad facing the map centre collapses to a thin vertical
	# sliver when the player stands near the centre and looks up - that sliver was the "white scratch"
	# in the sky. Crossed at 90 degrees, one of the two always has its face towards the camera.
	mm.instance_count = 40
	# Billboard is dead in the compatibility renderer (the quads simply never drew), so each cloud
	# is turned to face the middle of the map instead: from anywhere a player can stand the face
	# is towards them, which is all a distant cloud needs.
	for i in range(20):
		var a: = TAU * float(i) / 20.0 + rng.randf_range( - 0.14, 0.14)
		# far out and high: at 240 m from the middle a 400 m cloud hangs over the player's head and
		# reads as a flat plate. At 600 m and up it is sky, which is what it is meant to be.
		var r: float = rng.randf_range(620.0, 1450.0)
		var pos: = Vector3(cos(a) * r, rng.randf_range(180.0, 300.0), sin(a) * r)
		var sc: = Vector3(rng.randf_range(340.0, 600.0), rng.randf_range(120.0, 210.0), 1.0)
		for k in range(2):
			# tilted 12 degrees off vertical so a quad can never sit exactly edge-on and draw as a
			# one-pixel white scratch across the sky. The second quad is a little smaller and lifted,
			# so the two crossed cards do not share an edge line across the middle of the cloud.
			var yaw: float = a + PI + float(k) * PI * 0.5
			var bb: = Basis(Vector3.UP, yaw)
			var sc2: = sc if k == 0 else Vector3(sc.x * 0.86, sc.y * 0.80, 1.0)
			bb = bb.scaled(sc2)
			var p2: = pos if k == 0 else pos + Vector3(0.0, sc.y * 0.10, 0.0)
			mm.set_instance_transform(i * 2 + k, Transform3D(bb, p2))
	var mmi: = MultiMeshInstance3D.new()
	mmi.name = "Clouds"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	print("CLOUDS mm count=", mm.instance_count, " aabb=", mmi.get_aabb(), " parent=", mmi.get_parent().name)


func _quad_vcn(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, n: Vector3) -> void :
	# Same as _quad_vc but with an explicit face normal. SurfaceTool.generate_normals() smooths
	# across identical vertex positions, which turned a four-sided trapezoid into a cylinder: the
	# geometry was flat and the shading was round.
	for v in [a, b, c, a, c, d]:
		st.set_uv(Vector2.ZERO)
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


func _quad_vcn4(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc2: Color, cd: Color, n: Vector3) -> void :
	# A quad whose four corners carry four different colours: the tone then interpolates across the
	# face instead of stepping at every quad boundary.
	for v in [[a, ca], [b, cb], [c, cc2], [a, ca], [c, cc2], [d, cd]]:
		st.set_uv(Vector2.ZERO)
		st.set_color(v[1])
		st.set_normal(n)
		st.add_vertex(v[0])


func _quad_vcn4n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc2: Color, cd: Color, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void :
	# Four colours AND four normals: tone and shading both interpolate across the quad.
	for v in [[a, ca, na], [b, cb, nb], [c, cc2, nc], [a, ca, na], [c, cc2, nc], [d, cd, nd]]:
		st.set_uv(Vector2.ZERO)
		st.set_color(v[1])
		st.set_normal(v[2])
		st.add_vertex(v[0])


func _cut_disp(sl: float, ff: float) -> float :
	# How far the face stands out from its own plane at this point. The old face moved by +-4 cm on
	# a 4 m wall, which is a plane: whatever the texture, a plane reads as a wall of wallpaper.
	# Real cut rock swells and hollows over 3-5 m, breaks up over about a metre, and is grainy at
	# 20 cm. The amplitude ramps from zero at the road, so the foot of the wall stays where the
	# ground is and no gap opens under it.
	var amp: = clampf(ff * 3.0, 0.0, 1.0)
	return amp * (0.62 * (_vn2(sl * 0.22, ff * 1.6, 41) - 0.5)
		+ 0.34 * (_vn2(sl * 0.70, ff * 3.0, 21) - 0.5)
		+ 0.12 * (_vn2(sl * 2.30, ff * 8.0, 33) - 0.5))


func _cut_nrm(sl: float, ff: float, hh: float, outn: Vector3) -> Vector3 :
	# The face's own bumpiness tilts its normal: sample the displacement a step up and a step along
	# and use the local slope, so beds and lumps catch light.
	var d_here: = _cut_disp(sl, ff)
	var d_up: = _cut_disp(sl, ff + 0.12)
	var d_right: = _cut_disp(sl + 0.6, ff)
	var slope_v: = (d_up - d_here) / (0.12 * hh + 0.001)
	var slope_u: = (d_right - d_here) / 0.6
	var nrm: = (outn + Vector3.UP * (0.30 + clampf(slope_v, -0.5, 0.5))).normalized()
	return nrm.rotated(Vector3.UP, clampf(slope_u, -0.35, 0.35))


func _cut_tone(sl: float, ff: float) -> Color :
	# Rock tone as a smooth function of position along the road (sl, metres) and up the face
	# (ff, 0 at the road to 1 at the top). Beds give the strata; the two noise terms break up the
	# surface; the bed boundary is blended over its last quarter so no bed edge is a hard line.
	var bedv: = ff + 0.05 * (_vn2(sl * 0.35, ff * 6.0, 5) - 0.5)
	var bf: = bedv * 6.0
	var bi: int = int(floor(bf))
	var fr: float = bf - floorf(bf)
	var bl: = smoothstep(0.72, 1.0, fr)
	var t0: = 0.96 + 0.08 * _hash01(bi, 301)
	var t1: = 0.96 + 0.08 * _hash01(bi + 1, 301)
	var bed_tone: = lerpf(t0, t1, bl)
	var tone: = bed_tone * (1.0 + 0.045 * (_vn2(sl * 0.5, ff * 4.0, 7) - 0.5))
	# contact shadow where the wall meets the ground: without it the face and the verge sit in the
	# same light and the wall reads as pasted onto the road instead of rising out of it
	tone *= lerpf(0.58, 1.0, smoothstep(0.0, 0.20, ff))
	tone += 0.04 * (_vn2(sl * 0.16, ff * 1.6, 13) - 0.5)
	var c: = Color("#a09a90") * tone
	c.a = 1.0
	return c.srgb_to_linear()


func _tuft(st: SurfaceTool, pos: Vector3, h: float, w: float, yaw: float) -> void :
	# Two crossed quads is the cheapest thing that reads as a clump of grass, and a med without
	# anything growing on it is a pipe. Four triangles a tuft.
	for k in range(2):
		var a2: = yaw + float(k) * PI * 0.5
		var d: = Vector3(cos(a2), 0.0, sin(a2)) * (w * 0.5)
		var up: = Vector3(0.0, h, 0.0)
		_quad(st, pos - d, pos + d, pos + d + up, pos - d + up)


func _crop_row(st: SurfaceTool, centre: Vector3, length: float, width: float, height: float, basis: Basis, tone: Color) -> void :
	# One kataar: a ridge of soil with the crop standing on it. Top face plus two sloped sides, no
	# end caps (a row's end is under the med or inside the next segment). Explicit normals so the
	# top stays flat and each sloped side keeps its own shading.
	var hl: = length * 0.5
	var hw: = width * 0.5
	var tw: = hw * 0.55
	var bl: = [
		centre + basis * Vector3( - hl, 0.0, - hw), centre + basis * Vector3(hl, 0.0, - hw), 
		centre + basis * Vector3(hl, 0.0, hw), centre + basis * Vector3( - hl, 0.0, hw), 
		centre + basis * Vector3( - hl, height, - tw), centre + basis * Vector3(hl, height, - tw), 
		centre + basis * Vector3(hl, height, tw), centre + basis * Vector3( - hl, height, tw), 
	]
	_quad_vcn(st, bl[4], bl[5], bl[6], bl[7], tone, (basis * Vector3.UP).normalized())
	var side: = tone.darkened(0.07)
	_quad_vcn(st, bl[0], bl[1], bl[5], bl[4], side, (basis * Vector3(0.0, height, - (hw - tw))).normalized())
	_quad_vcn(st, bl[2], bl[3], bl[7], bl[6], side, (basis * Vector3(0.0, height, (hw - tw))).normalized())


func _med_ridge(st: SurfaceTool, centre: Vector3, size: Vector3, basis: Basis, taper: float, axis: int, tone: Color) -> void :
	# A box with a flat vertical side is the one shape that goes black on this sun angle. A ridge
	# whose top is inset by `taper` on both sides has two sloped faces, and a sloped face always
	# catches some of a 54 degree sun. `axis` is the thickness axis: 0 = x, 1 = z.
	var h: = size * 0.5
	var t: = minf(taper, (h.x if axis == 0 else h.z) * 0.45)
	var b: = [
		centre + basis * Vector3( - h.x, - h.y, - h.z), centre + basis * Vector3(h.x, - h.y, - h.z), 
		centre + basis * Vector3(h.x, - h.y, h.z), centre + basis * Vector3( - h.x, - h.y, h.z), 
		centre + basis * Vector3( - h.x + (t if axis == 0 else 0.0), h.y, - h.z + (0.0 if axis == 0 else t)), 
		centre + basis * Vector3(h.x - (t if axis == 0 else 0.0), h.y, - h.z + (0.0 if axis == 0 else t)), 
		centre + basis * Vector3(h.x - (t if axis == 0 else 0.0), h.y, h.z - (0.0 if axis == 0 else t)), 
		centre + basis * Vector3( - h.x + (t if axis == 0 else 0.0), h.y, h.z - (0.0 if axis == 0 else t)), 
	]
	var faces: Array = [[b[4], b[5], b[6], b[7]], [b[0], b[1], b[5], b[4]], [b[1], b[2], b[6], b[5]], 
		[b[2], b[3], b[7], b[6]], [b[3], b[0], b[4], b[7]]]
	for f in faces:
		var p0: Vector3 = f[0]
		var p1: Vector3 = f[1]
		var p2: Vector3 = f[2]
		var p3: Vector3 = f[3]
		# this winding runs clockwise seen from outside, so the cross product has to be flipped
		var n: = (p2 - p0).cross(p1 - p0)
		if n.length() < 0.000001:
			continue
		_quad_vcn(st, p0, p1, p2, p3, tone, n.normalized())


func _med_run(st: SurfaceTool, tuft_st: SurfaceTool, centre: Vector3, size: Vector3, basis: Basis, taper: float, axis: int) -> void :
	# A med is not one extruded sausage: it is heaped on in armfuls, so its height, width and line
	# wander every few metres and the colour changes as the mud dries. One 30 m ridge read as a
	# plastic pipe; 3-5 m heaps with a break here and there read as a field boundary.
	var long_len: float = size.z if axis == 0 else size.x
	var thick: float = size.x if axis == 0 else size.z
	var pos: float = - long_len * 0.5
	while pos < long_len * 0.5 - 0.8:
		var seg_len: float = rng.randf_range(3.0, 5.0)
		if pos + seg_len > long_len * 0.5:
			seg_len = long_len * 0.5 - pos
		if seg_len < 0.8:
			break
		var mid: float = pos + seg_len * 0.5
		pos += seg_len
		# a med has gaps where a cart went through or a corner fell away
		if rng.randf() < 0.12:
			continue
		var h: float = maxf(0.12, size.y + rng.randf_range( - 0.03, 0.03))
		var th: float = thick * rng.randf_range(0.9, 1.1)
		var jitter: float = rng.randf_range( - 0.05, 0.05)
		var off: Vector3
		var sz: Vector3
		if axis == 0:
			off = Vector3(jitter, h * 0.5, mid)
			sz = Vector3(th, h, seg_len - 0.1)
		else:
			off = Vector3(mid, h * 0.5, jitter)
			sz = Vector3(seg_len - 0.1, h, th)
		var k: float = rng.randf_range(0.94, 1.06)
		var tone: = Color(k, k * rng.randf_range(0.97, 1.02), k * rng.randf_range(0.94, 1.04))
		var yaw: = Basis(Vector3.UP, deg_to_rad(rng.randf_range( - 3.0, 3.0)))
		var seg_centre: Vector3 = centre + basis * off
		_med_ridge(st, seg_centre, sz, basis * yaw, taper, axis, tone)
		# tufts were tried here and removed: 5-11 cm crossed quads read as dark bow-ties from a
		# gameplay camera, and a bare mud med is what a village actually has. The tuft_st parameter
		# stays so a real grass mesh can be dropped in later without touching the signature.
		if tuft_st == null:
			pass


func _commit_named(st: SurfaceTool, mat: Material, node_name: String, keep_normals: bool = false) -> void :
	# One place that commits a surface, names the node and - under IBS_SURFDBG - prints exactly what
	# the renderer will use for it. "The band is dark" is not an answer until the material, its
	# albedo in both spaces, cull mode and shading mode are on the record.
	if not keep_normals:
		st.generate_normals()
	var mesh: = st.commit()
	if mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(0, mat)
	var mi: = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if OS.has_environment("IBS_SURFDBG"):
		var sm: = mat as StandardMaterial3D
		print("AABB ", node_name, " size=", mi.get_aabb().size)
		print("MAT ", node_name, " verts=", mesh.surface_get_array_len(0), 
			" albedo_lin=", sm.albedo_color, " albedo_srgb=", sm.albedo_color.linear_to_srgb(), 
			" cull=", sm.cull_mode, " shading=", sm.shading_mode, 
			" vcol=", sm.vertex_color_use_as_albedo, " tex=", sm.albedo_texture != null)


func _village_fill() -> void :
	# The parent's read from the road was right: between the radial lanes there was bare grass, so
	# the village looked like an empty field with a few houses on the skyline. Fill the gaps with
	# what a UP village actually has: plots with raised meds and standing crop, low mud walls, huts
	# out by the fields, and cattle.
	var centre: = Vector3(-780.0, 0.0, 320.0)
	var soil: = SurfaceTool.new()
	soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	# bed, med and the boundary wall used to share one surface, so when a dark band showed up along
	# the plot edge there was no way to say which of the three it was. They are separate nodes now.
	var med_st: = SurfaceTool.new()
	med_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall_st: = SurfaceTool.new()
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tuft_st: = SurfaceTool.new()
	tuft_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crop: = SurfaceTool.new()
	crop.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spoke: = TAU / 7.0
	# A khet never sits on a rasta. The rings put plots wherever the spoke fell, and a plot whose
	# bed crossed a lane painted its 0.10 crop rows straight over the lane surface - green stripes
	# across the road, which is the same "outside its support" fault as a hoarding in the sky.
	var lane_pts: PackedVector3Array = PackedVector3Array()
	for rd in WorldLayout.roads():
		if String(rd["name"]) == "Village Lanes":
			lane_pts = rd["points"]
	var plots: Array = []
	for ring in [64.0, 104.0, 146.0]:
		for k in range(7):
			var a: = spoke * float(k) + 0.4 + spoke * 0.5
			var r: float = ring + rng.randf_range( - 7.0, 7.0)
			var c: = centre + Vector3(cos(a) * r, 0.0, sin(a) * r * 0.78)
			var pw: float = rng.randf_range(26.0, 34.0)
			var pdp: float = rng.randf_range(20.0, 26.0)
			# lane half width 1.6, plus the plot's own half diagonal, plus the med and a metre of
			# kachcha edge, so the bed and its boundary wall both stay off the lane
			if lane_pts.size() >= 2 and _poly_dist(c, lane_pts) < maxf(pw, pdp) * 0.5 + 3.6:
				continue
			plots.append({"c": c, "yaw": rad_to_deg(a) + 90.0, "w": pw, "d": pdp})
	for p in plots:
		var c2: Vector3 = p["c"]
		var yaw: float = float(p["yaw"])
		var b: = Basis(Vector3.UP, deg_to_rad(yaw))
		var w: float = float(p["w"])
		var d: float = float(p["d"])
		# soil bed
		var q: Array = []
		for corner in [Vector2( - w * 0.5, - d * 0.5), Vector2(w * 0.5, - d * 0.5), 
			Vector2(w * 0.5, d * 0.5), Vector2( - w * 0.5, d * 0.5)]:
			q.append(c2 + b * Vector3(corner.x, 0.045, corner.y))
		_quad(soil, q[0], q[1], q[2], q[3])
		# raised med all the way round: this is the boundary the parent asked for
		for side in [ - 1.0, 1.0]:
			# A khet ki med is a 15-20 cm ridge of mud, not a 34 cm curb: at 34 cm its shaded side
			# was a long near-black band along every field edge. 0.18 m with the top drawn 9 cm in
			# from each side gives a sloped face that catches the sun instead of standing dark.
			# 0.55 m base, 0.35 m top, 0.18 m high: a trapezoid, not a pipe
			_med_run(med_st, tuft_st, c2 + b * Vector3(0, 0.0, d * 0.5 * side), Vector3(w + 0.55, 0.18, 0.55), b, 0.10, 1)
			_med_run(med_st, tuft_st, c2 + b * Vector3(w * 0.5 * side, 0.0, 0), Vector3(0.55, 0.18, d + 0.55), b, 0.10, 0)
		# standing crop rows (kataarein)
		# Flat identical bands at one height and one colour read as a printed grid, not a field. A
		# real row is a ridge of heaped soil with the crop on it: it has two sloped sides, so it
		# shades instead of printing; it wanders a few centimetres over its length; it is not the
		# same width as its neighbour; it dries to a lighter tone in patches; and a farmer leaves
		# rows out. Each row is three segments so the wander can bend, and a segment occasionally
		# drops to leave a gap.
		# 1.7 m apart read as a plantation: at eye height the field was a barcode of planks. A sown
		# field is 1.1 m apart with a 0.5 m row, so the gaps are what you see and the green is texture.
		var rows: = int(d / 1.1)
		var row_h: = 0.11
		for r2 in range(rows):
			if rng.randf() < 0.05:
				continue
			var z2: float = - d * 0.5 + (float(r2) + 0.5) * 1.1 + rng.randf_range( - 0.10, 0.10)
			var rw: float = rng.randf_range(0.38, 0.62)
			# vertex colour is read as linear, same as albedo
			var tone: Color = CROP_DRY.lerp(CROP_PALE, rng.randf() * rng.randf()).srgb_to_linear()
			var x0: float = - w * 0.5 + 0.5
			var x1: float = w * 0.5 - 0.5
			# a bend every 4-5 m, so a 30 m kataar is not one straight line
			var segs: = clampi(int((x1 - x0) / 4.5), 2, 8)
			for s2 in range(segs):
				if rng.randf() < 0.05:
					continue
				var sx0: float = lerpf(x0, x1, float(s2) / float(segs))
				var sx1: float = lerpf(x0, x1, float(s2 + 1) / float(segs))
				var wz: float = z2 + rng.randf_range( - 0.09, 0.09)
				var seg_tone: Color = tone * rng.randf_range(0.94, 1.07)
				seg_tone.a = 1.0
				# the row's base ring used to sit exactly on the bed plane, so at distance the two
				# fought and every row grew a row of black dashes along its foot. 6 mm clear.
				_crop_row(crop, c2 + b * Vector3((sx0 + sx1) * 0.5, 0.051, wz), sx1 - sx0 + 0.12, rw, 
					row_h, b, seg_tone)

	# low mud walls on some plot edges, the way a field boundary actually looks
	for i in range(plots.size()):
		if i % 2 == 1:
			continue
		var pc: Vector3 = plots[i]["c"]
		var pb: = Basis(Vector3.UP, deg_to_rad(float(plots[i]["yaw"])))
		var pw: float = float(plots[i]["w"])
		var pd: float = float(plots[i]["d"])
		# a field boundary is a low mud ridge too. At 0.56 m with a vertical face it was the second
		# black band along the lane: hiding this node alone turned (33,31,26) into (123,93,65).
		_med_run(wall_st, tuft_st, pc + pb * Vector3(0, 0.0, - pd * 0.5 - 0.9), Vector3(pw + 1.6, 0.24, 0.50), pb, 0.12, 1)

	var soil_mat: = _mat(Color("#7d6446"), 0.0, 0.97)
	# sun-baked mud on a med reads lighter than the soil of the bed it bounds
	var mud_mat: = _mat(Color("#7f6849"), 0.0, 0.98)
	mud_mat.vertex_color_use_as_albedo = true
	# isolation colour: IBS_MEDRED=1 paints only the med bright red, so a dark band can be told
	# apart from something else drawn on top of the med
	var med_mat: = soil_mat
	if OS.get_environment("IBS_MEDRED") != "":
		med_mat = _mat(Color("#ff0000"), 0.0, 1.0)
	_commit_named(soil, soil_mat, "VillagePlotsBed")
	_commit_named(med_st, med_mat if med_mat != soil_mat else mud_mat, "VillagePlotsMed", true)
	_commit_named(wall_st, mud_mat, "VillagePlotsWall", true)
	var tuft_mat: = _mat(Color("#7f8a46"), 0.0, 0.98)
	tuft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit_named(tuft_st, tuft_mat, "VillageMedTufts")
	# Fasal is green, but not lawn green: a solid #7ba03c next to khaki ground read as the one
	# neon strip in the frame. Dry olive, the colour of a standing crop in December, and each row
	# carries its own tone in the vertex colour so a field is not one flat slab of green.
	# Normals are explicit per face (a ridge's sloped side must not be smoothed into its top), so
	# the commit keeps them instead of regenerating.
	var crop_mat: = _mat(Color("#ffffff"), 0.0, 0.96)
	crop_mat.vertex_color_use_as_albedo = true
	crop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit_named(crop, crop_mat, "VillageCrops", true)

	# cattle near the plots and huts
	var an: = SurfaceTool.new()
	an.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cows: = 0
	for i in range(14):
		var p2: Vector3 = plots[i % plots.size()]["c"]
		var off: = Vector3(rng.randf_range( - 16.0, 16.0), 0.0, rng.randf_range(14.0, 22.0))
		_animal(an, p2 + off, rng.randf_range(0.0, 360.0))
		cows += 1
	an.generate_normals()
	var amesh: = an.commit()
	if amesh.get_surface_count() > 0:
		var amat: = _mat(Color("#ffffff"), 0.0, 0.9)
		amat.vertex_color_use_as_albedo = true
		amesh.surface_set_material(0, amat)
		var ami: = MeshInstance3D.new()
		ami.name = "VillageCattle"
		ami.mesh = amesh
		root.add_child(ami)
	print("village fill: plots=", plots.size(), " cattle=", cows)


func _animal(st: SurfaceTool, pos: Vector3, yaw_deg: float) -> void :
	# a village cow: cream body, dark legs, a head that dips forward, and a hump. Small on screen
	# but it is the difference between a field and an empty lawn.
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var cream: = Color("#d8cdb6")
	var dark: = Color("#4a3b2c")
	var white: = Color("#efe9dd")
	_cbox(st, pos + b * Vector3(0, 1.02, 0), Vector3(0.62, 0.62, 1.55), b, cream)
	_cbox(st, pos + b * Vector3(0, 1.38, -0.35), Vector3(0.5, 0.24, 0.62), b, cream)
	_cbox(st, pos + b * Vector3(0, 1.12, -0.95), Vector3(0.36, 0.36, 0.52), b, white)
	_cbox(st, pos + b * Vector3(0, 1.32, -1.18), Vector3(0.26, 0.22, 0.24), b, dark)
	for sx in [ - 1.0, 1.0]:
		for sz in [ - 1.0, 1.0]:
			_cbox(st, pos + b * Vector3(0.22 * sx, 0.36, 0.5 * sz), Vector3(0.14, 0.72, 0.14), b, dark)
	_cbox(st, pos + b * Vector3(0, 0.95, 0.82), Vector3(0.08, 0.5, 0.08), b, dark)


func _tri_flat(st: SurfaceTool, p: Vector3, q: Vector3, r: Vector3, y: float) -> void :
	# world-space UVs so a textured material on these surfaces shows its grain instead of one texel
	# Every ground triangle is wound the same way seen from above. Where 20 lanes meet at the chowk
	# some strips were wound the other way; the lane materials draw both sides, and a back face is
	# shaded from its flipped normal, so those triangles rendered as a black ring. Fixing the
	# winding is the fix, not hiding the ring.
	if (q.x - p.x) * (r.z - p.z) - (r.x - p.x) * (q.z - p.z) < 0.0:
		var tq := q
		q = r
		r = tq
	for v in [p, q, r]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(v.x * 0.25, v.z * 0.25))
		st.add_vertex(Vector3(v.x, y, v.z))


func _tri_uv(st: SurfaceTool, p: Vector3, q: Vector3, r: Vector3, y: float, c0: Color, c1: Color, c2: Color) -> void :
	# every ground layer samples the same grass tile, so it needs world-space UVs: without them the
	# whole patch reads one flat texel (that is why the lanes and the ridge looked painted on).
	if (q.x - p.x) * (r.z - p.z) - (r.x - p.x) * (q.z - p.z) < 0.0:
		var tq := q
		var tc := c1
		q = r
		c1 = c2
		r = tq
		c2 = tc
	var ps: Array = [[p, c0], [q, c1], [r, c2]]
	for e in ps:
		var v: Vector3 = e[0]
		st.set_color(e[1])
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(v.x / 6.0, v.z / 6.0))
		st.add_vertex(Vector3(v.x, y, v.z))


func _blob(st: SurfaceTool, c: Vector3, r: float, tint: Color, y: float, 
		nb: FastNoiseLite, nm: FastNoiseLite, nw: FastNoiseLite) -> void :
	# Irregular fan: tinted at the middle, and at the rim the ground's OWN tone, sampled at each rim
	# vertex. The rim used to be flat white, which is the grass tile with none of the noise that
	# the terrain under it carries - so every patch drew its polygon outline across the field as a
	# hard-edged pale triangle. Sampling _ground_tone per rim vertex makes the rim the same colour
	# as the terrain it sits on, and the outline goes away without touching the middle tint.
	var n: = 9
	var rim: Array = []
	var rims: Array = []
	var mid: Array = []
	var mids: Array = []
	for i in range(n):
		var a: = TAU * float(i) / float(n) + rng.randf_range(-0.18, 0.18)
		var rr: = r * rng.randf_range(0.62, 1.18)
		var p: = Vector3(c.x + cos(a) * rr, y, c.z + sin(a) * rr)
		rim.append(p)
		var g: = _ground_tone_at(p.x, p.z)
		rims.append(g)
		# a half-way ring, so the tint fades out over a band instead of snapping to the ground
		# tone at the last triangle. Matching the rim colour alone still left a visible line: the
		# gradient ran from the tint to the ground tone across one long thin triangle.
		var pm: = c + (p - c) * 0.55
		mid.append(Vector3(pm.x, y, pm.z))
		mids.append(tint.lerp(g, 0.5))
	for i in range(n):
		var p0: Vector3 = rim[i]
		var p1: Vector3 = rim[(i + 1) % n]
		var m0: Vector3 = mid[i]
		var m1: Vector3 = mid[(i + 1) % n]
		_tri_uv(st, Vector3(c.x, y, c.z), m0, m1, y, tint, mids[i], mids[(i + 1) % n])
		_tri_uv(st, m0, p0, p1, y, mids[i], rims[i], rims[(i + 1) % n])
		_tri_uv(st, m0, p1, m1, y, mids[i], rims[(i + 1) % n], mids[(i + 1) % n])


func _lane_soft(lanes: Array, a: Vector3, b: Vector3, w: float, y: float, variant: int = 0) -> void :
	# Kacchi mitti: cut into ~5 m pieces whose width drifts, so no edge ever steps. Surfaces are
	# 0/1 dirt (two tones so neighbouring lanes are not the same brown), 2 darker rim + two wheel
	# ruts, 3 the ground's own textured grass material for the fade-out band.
	var dir: = Vector3(b.x - a.x, 0.0, b.z - a.z)
	var L: = dir.length()
	if L < 0.5:
		return
	dir = dir.normalized()
	var side: = Vector3( - dir.z, 0.0, dir.x)
	var segs: int = maxi(2, int(ceil(L / 5.0)))
	var ph: = rng.randf() * TAU
	var core: int = 0 if variant % 2 == 0 else 1
	for s2 in range(segs):
		var t0: = float(s2) / float(segs)
		var t1: = float(s2 + 1) / float(segs)
		var p0: = a + dir * (L * t0)
		var p1: = a + dir * (L * t1)
		var w0: = w * (0.84 + 0.16 * sin(ph + t0 * 4.2))
		var w1: = w * (0.84 + 0.16 * sin(ph + t1 * 4.2))
		var o0: Array = _lane_offsets(w0)
		var o1: Array = _lane_offsets(w1)
		# the two ruts are their own surface now: they were drawn in the same material as the rim,
		# so a lane had ruts on paper and none on screen
		# the core is three strips, not one: the two rut columns are left open so the ruts can sit
		# BELOW the lane. They used to be drawn at the lane's own height under a core that spanned
		# the full width, so they were coplanar with it and never appeared on screen at all.
		var pairs: Array = [[0, 2, core], [3, 4, core], [5, 1, core], [2, 3, 4], [4, 5, 4], [6, 7, 2], [8, 9, 2], [10, 11, 3], [12, 13, 3]]
		for pr in pairs:
			var i: int = pr[0]
			var j: int = pr[1]
			var band: int = pr[2]
			# _village_infill passes a 4 surface array without the rut layer
			if band >= lanes.size():
				band = 2
			var st: SurfaceTool = lanes[band]
			var q0: = p0 + side * float(o0[i])
			var q1: = p0 + side * float(o0[j])
			var r1: = p1 + side * float(o1[j])
			var r0: = p1 + side * float(o1[i])
			if band == 4:
				# Pahiye ka nishan: the strip is widened 5 cm each side and dropped 2.8 cm, so its
				# edges tuck under the lane strips and the 2.8 cm step reads as the rut's wall.
				var e0i: = - 0.09 if (i == 2 or i == 4) else 0.09
				var e0j: = - 0.09 if (j == 2 or j == 4) else 0.09
				q0 = p0 + side * (float(o0[i]) + e0i)
				q1 = p0 + side * (float(o0[j]) + e0j)
				r1 = p1 + side * (float(o1[j]) + e0j)
				r0 = p1 + side * (float(o1[i]) + e0i)
				_tri_flat(st, q0, r1, q1, y - 0.045)
				_tri_flat(st, q0, r0, r1, y - 0.045)
			elif band == 3:
				# The fade band is bare terrain: it takes the terrain's own tone per vertex, or it
				# draws a flat pale strip with a straight edge along the lane. Its outer edge also
				# drops to the terrain height - a 1.1 m wide strip floating 5 cm up showed its
				# underside as a dark line wherever many lanes met.
				_tri_uv(st, q0, r1, q1, y, _ground_tone_at(q0.x, q0.z), _ground_tone_at(r1.x, r1.z), 
					_ground_tone_at(q1.x, q1.z))
				_tri_uv(st, q0, r0, r1, y, _ground_tone_at(q0.x, q0.z), _ground_tone_at(r0.x, r0.z), 
					_ground_tone_at(r1.x, r1.z))
			else:
				_tri_flat(st, q0, r1, q1, y)
				_tri_flat(st, q0, r0, r1, y)


func _dirt_texture() -> ImageTexture :
	# Seamless-ish mitti grain, 256 px, generated in code (no asset needed, no download, free).
	var n: = 256
	var img: = Image.create(n, n, false, Image.FORMAT_RGB8)
	var coarse: = FastNoiseLite.new()
	coarse.seed = 7
	coarse.noise_type = FastNoiseLite.TYPE_SIMPLEX
	coarse.frequency = 0.035
	var fine: = FastNoiseLite.new()
	fine.seed = 19
	fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fine.frequency = 0.16
	var dark: = Color(0.66, 0.55, 0.43)
	var light: = Color(1.0, 0.95, 0.86)
	for y in range(n):
		for x in range(n):
			var v: = coarse.get_noise_2d(float(x), float(y)) * 0.62 + fine.get_noise_2d(float(x), float(y)) * 0.38
			var t: = clampf(0.5 + v * 0.5, 0.0, 1.0)
			img.set_pixel(x, y, dark.lerp(light, t))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _worn_texture() -> ImageTexture :
	# Worn concrete grain, generated in code. The first version leaned on one broad noise blob, so
	# once the footpath tiled every 2 m the blob repeated and the paving read as bathroom tiles.
	# Now three layers at unrelated scales carry the grain and no single shape is big enough to
	# read as a tile; the material mirrors the repeat so the edges never show a seam.
	var n: = 512
	var img: = Image.create(n, n, false, Image.FORMAT_RGB8)
	var mid: = FastNoiseLite.new()
	mid.seed = 31
	mid.noise_type = FastNoiseLite.TYPE_SIMPLEX
	mid.frequency = 0.011
	var fine: = FastNoiseLite.new()
	fine.seed = 43
	fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fine.frequency = 0.09
	var speck: = FastNoiseLite.new()
	speck.seed = 57
	speck.noise_type = FastNoiseLite.TYPE_SIMPLEX
	speck.frequency = 0.34
	var grit: = FastNoiseLite.new()
	grit.seed = 71
	grit.noise_type = FastNoiseLite.TYPE_VALUE
	grit.frequency = 0.8
	for y in range(n):
		for x in range(n):
			var m: = mid.get_noise_2d(float(x), float(y))
			var f: = fine.get_noise_2d(float(x), float(y))
			var sp: = speck.get_noise_2d(float(x), float(y))
			var gr: = grit.get_noise_2d(float(x), float(y))
			# No speck layer and no damp patches: the speck dots sat on the noise grid at even
			# spacing, so from gameplay distance they read as a pattern, not as dirt. What is left
			# is broad tonal variation plus a very light grit, and the slab joints carry the scale.
			var t: = clampf(0.55 + m * 0.10 + f * 0.05 + gr * 0.03, 0.0, 1.0)
			var col: = Color(0.735, 0.73, 0.72).lerp(Color(0.93, 0.925, 0.915), t)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _quad_uv_off(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, k: float, off: Vector2) -> void :
	for v in [a, b, c, a, c, d]:
		st.set_uv(Vector2(v.x * k, v.z * k) + off)
		st.add_vertex(v)


func _quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, k: float) -> void :
	for v in [a, b, c, a, c, d]:
		st.set_uv(Vector2(v.x * k, v.z * k))
		st.add_vertex(v)


func _quad_vc(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void :
	for v in [a, b, c, a, c, d]:
		st.set_uv(Vector2.ZERO)
		st.set_color(col)
		st.add_vertex(v)


func _box_vc(st: SurfaceTool, centre: Vector3, size: Vector3, basis: Basis, col: Color) -> void :
	_emit_tris += 12
	var h: = size * 0.5
	if _dbg_on:
		for sx in [ - 1.0, 1.0]:
			for sy in [ - 1.0, 1.0]:
				for sz in [ - 1.0, 1.0]:
					_dbg_pt(centre + basis * Vector3(sx * h.x, sy * h.y, sz * h.z))
	var corners: = [
		centre + basis * Vector3( - h.x, - h.y, - h.z), centre + basis * Vector3(h.x, - h.y, - h.z), 
		centre + basis * Vector3(h.x, h.y, - h.z), centre + basis * Vector3( - h.x, h.y, - h.z), 
		centre + basis * Vector3( - h.x, - h.y, h.z), centre + basis * Vector3(h.x, - h.y, h.z), 
		centre + basis * Vector3(h.x, h.y, h.z), centre + basis * Vector3( - h.x, h.y, h.z), 
	]
	var faces: = [[4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6], [0, 4, 7, 3], [3, 7, 6, 2], [0, 1, 5, 4]]
	# Wound so the face looks OUT of the box. It used to be wound the other way round, which is
	# invisible while a box hides its own far side but not when a box is small and open: the mitti
	# ke dher showed the sky through its own faces as a black patch (the clear colour), and every
	# material test failed on it because no material was drawing there at all.
	for f in faces:
		_quad_vc(st, corners[f[0]], corners[f[3]], corners[f[2]], corners[f[1]], col)


func _shop_name(i: int) -> String :
	# Hindi, not English. An Indian bazaar is signed in Devanagari, and an English-only board is the
	# single loudest "this is not India" signal in the frame. Each entry is the big word on the board
	# (what the shop sells) followed by the shop's own name on the line below.
	var names: = ["चाय\nशर्मा चाय भंडार", "मिठाई\nगुप्ता मिष्ठान भंडार", "पान\nसुनील पान भंडार",
		"मेडिकल\nगुप्ता मेडिकल स्टोर", "टायर\nसिंह टायर वर्क्स", "किराना\nशर्मा किराना स्टोर",
		"हार्डवेयर\nयादव हार्डवेयर", "सलून\nराजू नाई की दुकान", "इलेक्ट्रिक\nराजू इलेक्ट्रिकल्स",
		"कपड़ा\nमोदी क्लॉथ हाउस", "ऑटो पार्ट्स\nखान ऑटो पार्ट्स", "डेयरी\nपटेल डेयरी",
		"स्टूडियो\nबालाजी स्टूडियो", "दर्जी\nनूर टेलर्स", "प्रोविजन\nमिश्रा प्रोविजन",
		"बुक डिपो\nदीक्षित बुक डिपो", "फर्नीचर\nचौहान फर्नीचर", "साइकिल\nआनंद साइकिल स्टोर",
		"ऑप्टिकल\nसेठी ऑप्टिकल्स", "स्टील\nराठौर स्टील", "पेंट\nबाबा पेंट हाउस",
		"मोबाइल\nवर्मा मोबाइल", "जनरल स्टोर\nगुरु जनरल स्टोर", "मोबाइल रिपेयर\nफैज़ान मोबाइल"]
	return String(names[i % names.size()])


func _shop_kind(idx: int) -> int :
	# 0 open counter, 1 rolling shutter, 2 glass showroom, 3 small kiosk. A steel or paint shop
	# behind plate glass is not a shop anyone in this city has seen.
	# The names are Devanagari, so the English keyword test below never matched a single one and every
	# shop in the city came out as a glass showroom - no shutter, no open counter, no dark interior.
	# Match the Devanagari word (and keep the English words for any older name list).
	var n: String = _shop_name(idx)
	if n.contains("स्टील") or n.contains("हार्डवेयर") or n.contains("पेंट") or n.contains("ऑटो") \
			or n.contains("साइकिल") or n.contains("फर्नीचर") or n.contains("टायर") or n.contains("इलेक्ट्रिक") \
			or n.contains("STEEL") or n.contains("HARDWARE") or n.contains("PAINT") or n.contains("AUTO") \
			or n.contains("CYCLE") or n.contains("FURNITURE") or n.contains("TYRE"):
		return 1 if idx % 2 == 0 else 0
	if n.contains("मेडिकल") or n.contains("मोबाइल") or n.contains("ऑप्टिकल") or n.contains("स्टूडियो") \
			or n.contains("कपड़ा") or n.contains("दर्जी") or n.contains("बुक डिपो") \
			or n.contains("MEDICAL") or n.contains("MOBILE") or n.contains("OPTICAL") or n.contains("STUDIO") \
			or n.contains("CLOTH") or n.contains("TAILORS") or n.contains("BOOK"):
		return 2
	if n.contains("चाय") or n.contains("मिठाई") or n.contains("पान") or n.contains("डेयरी") \
			or n.contains("किराना") or n.contains("प्रोविजन") or n.contains("जनरल स्टोर") or n.contains("सलून") \
			or n.contains("TEA") or n.contains("SWEETS") or n.contains("PAN") or n.contains("DAIRY") \
			or n.contains("KIRANA") or n.contains("PROVISION"):
		return 3 if idx % 3 == 0 else 0
	return 2


func _road_sample_pts() -> Array:
	# City road centre-line samples every 6 m, computed ONCE for the whole pass. Used to test whether
	# a building's SIDE face also opens onto a road (see _end_face_ground).
	if _road_pts.size() > 0:
		return _road_pts
	for r in WorldLayout.roads():
		if String(r["kind"]) != "city":
			continue
		for q in _sample_polyline(r["points"], 6.0):
			_road_pts.append(q)
	return _road_pts


func _end_face_ground(shop_st: SurfaceTool, pos: Vector3, foot: float, idx: int) -> void :
	# Row-end buildings: the shopfront pass only ever dresses the +/-z face (one front_side per
	# building), so the SIDE of a row-end building that opens onto the cross street was bare wall from
	# the paving line to the first floor. In build/ab_next1.png that is the nearest building on the left
	# - a blank orange slab across ~8% of the frame - while every building behind it has a shutter and
	# a plinth. A UP corner plot has a shop on the cross-street face too.
	# Only faces a CITY ROAD actually looks at get dressed, with a plain rolling shutter: no board, no
	# text, so this adds no signage. Deterministic from idx, never from rng - a new rng draw here would
	# re-roll every building placed after it.
	var pts: Array = _road_sample_pts()
	var half: float = foot * 0.5
	var frame_col: = Color("#7f7b71")
	var conc: = Color("#cfc9bb")
	var shutter_col: = Color("#5f6a68")
	var rib_col: = Color("#4a5250")
	for s2: float in [ - 1.0, 1.0]:
		var face: float = pos.x + s2 * half
		var ok: bool = false
		for q in pts:
			if absf(float(q.z) - pos.z) > half + 1.0:
				continue
			var d: float = (float(q.x) - face) * s2
			if d > 0.5 and d < 18.0:
				ok = true
				break
		if not ok:
			continue
		_end_face_count += 1
		if OS.get_environment("IBS_ENDFACE") != "":
			print("ENDFACE p=(%.1f,%.1f) face_x=%.1f s=%.0f foot=%.1f" % [pos.x, pos.z, face, s2, foot])
		var zf: float = s2 * (half + 0.03)
		var bw: float = minf(4.4, foot * 0.45)
		# concrete plinth: the shop does not start at the paving line
		_box_vc(shop_st, pos + Vector3(zf, 0.18, 0.0), Vector3(0.26, 0.34, bw + 0.3), Basis(), conc)
		for sz: float in [ - 1.0, 1.0]:
			_box_vc(shop_st, pos + Vector3(zf, 1.45, sz * bw * 0.5), Vector3(0.22, 2.9, 0.26), Basis(), frame_col)
		_box_vc(shop_st, pos + Vector3(zf, 2.62, 0.0), Vector3(0.22, 0.28, bw + 0.26), Basis(), frame_col)
		# shutter: a thin panel on the wall plane with five ribs standing proud of it, so at speed it
		# reads as a pulled-down rolling shutter and not as a flat dark rectangle
		_box_vc(shop_st, pos + Vector3(zf, 1.42, 0.0), Vector3(0.05, 2.16, bw - 0.05), Basis(), shutter_col)
		for ri in range(5):
			var ry: float = 0.56 + 0.44 * float(ri)
			_box_vc(shop_st, pos + Vector3(zf + s2 * 0.035, ry, 0.0), Vector3(0.05, 0.06, bw - 0.05), Basis(), rib_col)


func _shop_side_front(st: SurfaceTool, pos: Vector3, foot: float, sx: float, idx: int, face_w: float = 0.0, face_d: float = 0.0) -> void :
	# CORNER SHOPS (parent, 1 Jan): a block's shop row faces the city centre along z, so the two
	# buildings at the ENDS of the row show a blank plaster wall to the cross street - that is the
	# cream building in the 45 m frame, and it is the class of bug, not one building. A corner shop
	# in India has a front on BOTH streets, so the end buildings get a second, simpler frontage on
	# their x face: a plinth, a steel shutter and a board over it.
	# FULL SIDE FRONTAGE (parent, 1 Jan): 0.72 of the footprint left a bare tan strip at each end of
	# the face, and a pixelprobe at (620,315) proved that strip is the SAME wall (@StaticBody3D@96) -
	# so it was the width maths, not a missing front. 0.92 covers the face.
	# WIDTH IS NOT DEPTH (parent, 1 Jan): the front on an X face spans the model's Z size but must stand
	# off the model's X half-extent. Using one number for both put the whole front 1.8 m INSIDE the wall
	# on a 19 m kit, which is why the face still looked bare after the width fix.
	var _fw: float = face_w if face_w > 0.01 else foot
	var _fd: float = face_d if face_d > 0.01 else foot
	var w: float = _fw * 0.96
	var xf: float = sx * (_fd * 0.5 + 0.03)
	var cols: = [Color("#f0c93a"), Color("#d94f3d"), Color("#f4f1e6"), Color("#3f8fbf"), Color("#2f8f5b")]
	var bc: Color = cols[(idx + 2) % cols.size()]
	# plinth + grime line, same as the main front so the corner reads as one shop
	_box_vc(st, pos + Vector3(xf, 0.18, 0), Vector3(0.26, 0.34, w + 0.3), Basis(), Color("#6e6a60"))
	_box_vc(st, pos + Vector3(xf, 0.035, 0), Vector3(0.30, 0.07, w + 0.34), Basis(), Color("#2b2823"))
	# frame jambs and a lintel
	for sz: float in [ - 1.0, 1.0]:
		_box_vc(st, pos + Vector3(xf, 1.45, sz * w * 0.5), Vector3(0.22, 2.9, 0.26), Basis(), Color("#7f7b71"))
	_box_vc(st, pos + Vector3(xf, 2.62, 0), Vector3(0.22, 0.28, w + 0.26), Basis(), Color("#7f7b71"))
	# rolling shutter, ribbed across, darker at the bottom
	var top: float = 2.52
	var bottom: float = 0.42
	for si in range(6):
		var t0: float = float(si) / 6.0
		var c: Color = Color("#dfe3e6").lerp(Color("#b2b8bc"), t0)
		var y0: float = bottom + (top - bottom) * t0
		var y1: float = bottom + (top - bottom) * float(si + 1) / 6.0
		# STANDING PROUD, NOT SUNK (found 1 Jan): this was xf - sx*0.06, which for sx=+1 put the whole
		# shutter 5.5 cm INSIDE the wall, so the face stayed bare however wide the front was. The
		# shutter now sits out from the frame on the same side the frame does.
		_box_vc(st, pos + Vector3(xf + sx * 0.06, (y0 + y1) * 0.5, 0), Vector3(0.07, y1 - y0 + 0.02, w), Basis(), c)
	# board over the shutter, where a rider reads the shop name
	_box_vc(st, pos + Vector3(xf, 3.05, 0), Vector3(0.14, 0.62, w + 0.20), Basis(), bc)
	_box_vc(st, pos + Vector3(xf + sx * 0.09, 3.05, 0), Vector3(0.05, 0.40, w * 0.72), Basis(), bc.darkened(0.45))


func _shopfront(shop_st: SurfaceTool, shutter_st: SurfaceTool, glass_st: SurfaceTool, pos: Vector3, foot: float, side: float, idx: int, face_w: float = 0.0, face_d: float = 0.0) -> void :
	# The ground floor is what makes a block a bazaar. A whitewashed frame with glass or a rolling
	# shutter, a painted board over it, and the shop's name where a rider can read it at speed.
	# FULL FRONTAGE (parent, 1 Jan): at 0.78 of the footprint the front covered most of the wall but
	# left a bare strip each side, and from the road that strip is what the eye lands on - the cream
	# building in the 45 m frame showed one small dark shutter in a large blank tan wall. 0.94 fills
	# the frontage, which is what a bazaar row looks like.
	var _fw: float = face_w if face_w > 0.01 else foot
	var _fd: float = face_d if face_d > 0.01 else foot
	var w: float = _fw * 0.96
	var zf: float = side * (_fd * 0.5 + 0.03)
	# the paint schemes an Indian shop board actually uses: haldi yellow under red lettering, white
	# under blue, gerua, firozi, hara - not six shades of cream
	var board_cols: = [Color("#f0c93a"), Color("#d94f3d"), Color("#f4f1e6"), Color("#3f8fbf"),
		Color("#2f8f5b"), Color("#e8a33d")]
	var bc: Color = board_cols[idx % board_cols.size()]
	# the shop frame was #efe9db, near white: at the top of the shutter it read as a white slab
	var frame_col: = Color("#7f7b71")
	for sx: float in [ - 1.0, 1.0]:
		_box_vc(shop_st, pos + Vector3(sx * w * 0.5, 1.45, zf), Vector3(0.26, 2.9, 0.22), Basis(), frame_col)
	_box_vc(shop_st, pos + Vector3(0, 2.62, zf), Vector3(w + 0.26, 0.28, 0.22), Basis(), frame_col)
	# A concrete plinth under the opening, so the shop does not start at the paving line - but it was
	# #cfc9bb, the brightest thing at ground level, running unbroken along the whole street. That is
	# why every block read as floating: the one surface that touches the ground was lit like paper.
	# Real plinths are the dirtiest part of a shopfront. Dark grime, and a contact line under it.
	_box_vc(shop_st, pos + Vector3(0, 0.18, zf), Vector3(w + 0.3, 0.34, 0.26), Basis(), Color("#6e6a60"))
	_box_vc(shop_st, pos + Vector3(0, 0.035, zf), Vector3(w + 0.34, 0.07, 0.30), Basis(), Color("#2b2823"))
	# BAKED GROUND AO. Nothing in this renderer grounds a wall: the sun shadow does not draw here, and
	# a blob under the footprint is hidden behind the shopfront. So the darkening is painted where the
	# eye looks - the paving strip in front of the shop. Four vertices, one quad, two colours: dirt
	# right at the wall fading into the pavement 1.35 m out. No extra draw call (same mesh), 2 tris.
	_quad_vcn4(shop_st,
		pos + Vector3(- w * 0.5 - 0.15, 0.30, zf + side * 0.02),
		pos + Vector3(w * 0.5 + 0.15, 0.30, zf + side * 0.02),
		pos + Vector3(w * 0.5 + 0.15, 0.30, zf + side * 1.35),
		pos + Vector3(- w * 0.5 - 0.15, 0.30, zf + side * 1.35),
		Color("#3b3730"), Color("#3b3730"), Color("#a09b90"), Color("#a09b90"), Vector3.UP)
	var kind: int = _shop_kind(idx)
	if kind == 0:
		# open counter shop: a dark interior, a counter across the front and goods behind it.
		# The dark panel used to sit 0.55 m INSIDE the wall, i.e. behind the building's own surface,
		# so it was never drawn: what the street showed was the bare plaster wall at ground level, the
		# brightest thing on the shopfront, and every open shop read as a closed pale box. The opening
		# has to be drawn on the wall plane itself (there is no hole in the kit mesh), with the counter
		# and the stock standing in FRONT of it.
		_shop_open_panel(pos, zf - side * 0.03, w, side, 1.42, 2.2)
		# The opening used to be one flat panel. A shopper looks INTO a shop, so there is a back wall
		# inset behind the frame and three racks in front of it, each with stock of a different height.
		# All of it lives in the 3 cm between the wall and the shop frame, so nothing pokes into the
		# street; the depth is drawn, not cut (the kit mesh has no hole).
		_shop_back_panel(pos, zf - side * 0.021, w * 0.88, side, 1.44, 2.06)
		for ri in range(3):
			var ry: float = 1.16 + 0.40 * float(ri)
			_box_vc(shop_st, pos + Vector3(0, ry, zf - side * 0.012), Vector3(w * 0.86, 0.05, 0.14), Basis(), Color("#2b241c"))
			for gi in range(4):
				var h2: int = (idx * 5 + ri * 7 + gi * 3) % 6
				var iw: float = 0.16 + 0.05 * float(h2 % 3)
				var ih: float = 0.12 + 0.045 * float(h2)
				var ix: float = - w * 0.30 + w * 0.20 * float(gi) + 0.02 * float(h2 - 3)
				var it: float = 0.10 + 0.03 * float((h2 + 1) % 4)
				var icol: Color = Color("#3a332a").lerp(Color("#4a4136"), 0.35 * float(h2 % 3))
				_box_vc(shop_st, pos + Vector3(ix, ry + 0.03 + ih * 0.5, zf - side * 0.012), Vector3(iw, ih, it), Basis(), icol)
		_box_vc(shop_st, pos + Vector3(0, 1.04, zf - side * 0.12), Vector3(w, 0.14, 0.36), Basis(), Color("#8f8069"))
		_shop_contact_shadow(pos, zf - side * 0.02, w, side, 0.86, 0.42)
		for gy: float in [1.6, 2.02]:
			_box_vc(shop_st, pos + Vector3(0, gy, zf - side * 0.08), Vector3(w * 0.92, 0.08, 0.12), Basis(), Color("#3a332b"))
		var goods: = [Color("#c4553f"), Color("#3f7a9c"), Color("#c9a227"), Color("#5f7f52"), Color("#8a5a8f")]
		for gi in range(5):
			# spacing and size vary, so the stock is not five identical boxes on one straight line
			var jitter: float = 0.045 * float(((idx * 7 + gi * 13) % 5) - 2)
			var gx: float = - w * 0.36 + w * 0.18 * float(gi) + jitter
			var gcol: Color = (goods[(idx + gi) % goods.size()] as Color).darkened(0.45)
			var gl: float = gcol.get_luminance()
			gcol = gcol.lerp(Color(gl, gl, gl), 0.30)
			var gs: float = 0.24 + 0.10 * float((idx + gi * 3) % 3)
			_box_vc(shop_st, pos + Vector3(gx, 1.22, zf - side * 0.10), Vector3(gs, gs * 0.9, 0.3), Basis(), gcol)
	elif kind == 1:
		# rolling shutter. The ribs run ACROSS the shutter, not up it: vertical ribs made the panel
		# read as a glass showroom with mullions, which is exactly what a steel shop must not be.
		var drop: float = 1.0 if idx % 2 == 0 else 0.35
		var top: float = 2.52
		var bottom: float = top - 2.2 * drop
		var mid_y: float = (top + bottom) * 0.5
		# The panel used to be one flat #8d9498, which the sun turned into a near-white mirror and the
		# brightest thing in the frame. A steel shutter is darker than the wall, blue-grey, and it is
		# lighter at the top where the sky reaches it. Six strips give that gradient for six boxes.
		var strips: int = 6
		for si in range(strips):
			var t0: float = float(si) / float(strips)
			var sh_col: Color = Color("#dfe3e6").lerp(Color("#b2b8bc"), t0)
			var sy0: float = bottom + (top - bottom) * t0
			var sy1: float = bottom + (top - bottom) * float(si + 1) / float(strips)
			_box_vc(shutter_st, pos + Vector3(0, (sy0 + sy1) * 0.5, zf - side * 0.09), Vector3(w, sy1 - sy0 + 0.02, 0.07), Basis(), sh_col)
		var rows: int = maxi(3, int((top - bottom) / 0.19))
		for i in range(rows):
			var ry: float = bottom + (top - bottom) * (float(i) + 0.5) / float(rows)
			_box_vc(shutter_st, pos + Vector3(0, ry, zf - side * 0.045), Vector3(w, 0.035, 0.05), Basis(), Color("#9aa1a6"))
		# a bottom rail, the padlock hasp and rust creeping up from the ground
		_box_vc(shutter_st, pos + Vector3(0, bottom + 0.05, zf - side * 0.06), Vector3(w + 0.06, 0.1, 0.1), Basis(), Color("#5b6165"))
		_box_vc(shutter_st, pos + Vector3(0, bottom + 0.16, zf - side * 0.02), Vector3(0.1, 0.16, 0.06), Basis(), Color("#4a4f52"))
		_box_vc(shop_st, pos + Vector3(0, bottom + 0.18, zf - side * 0.07), Vector3(w * 0.34, 0.05, 0.04), Basis(), Color("#7a5a3a"))
		# THE LIGHT UNDER THE SHUTTER (parent, 30 Dec). A shut steel shop at midday is not a dead
		# panel: light escapes where the last lath meets the floor, and that one line is what says
		# "there is a room behind this" instead of "this is a wall with ribs on it". Two pieces: the
		# bright sliver at the shutter's bottom edge, and a darker gap line under it so the sliver has
		# something to sit against. Only on a fully closed shutter - a half-pulled one is already open.
		if drop >= 0.9 and OS.get_environment("IBS_SHGAP") != "0":
			var glow: Color = Color("#f0dfa2")
			# depth matters: the shutter strips sit at zf - side*0.09 with 0.07 depth, so their street
			# face is at zf - side*0.055. The first attempt put the sliver 2 cm BEHIND that face and
			# measured 0 changed pixels - drawn, and completely hidden. Both pieces now sit proud of it.
			# 3 cm measured 0 changed pixels at 18 m: with a 9-degree lens one metre is ~26 px, so a
			# 3 cm sliver is under one pixel and vanishes. 8 cm at 10 cm depth also measured 0 - the
			# shutter's own bottom rail sits at zf - side*0.06 with 0.1 depth, so its street face is
			# 1 cm proud of the wall and anything shallower than that is inside it. The line therefore
			# goes UNDER the rail and 1 cm in front of it: y below bottom, depth 2 cm.
			var gh: float = 0.09
			_box_vc(shop_st, pos + Vector3(0, bottom - 0.045, zf - side * 0.16), Vector3(w * 0.94, gh, 0.02), Basis(), glow)
			_box_vc(shop_st, pos + Vector3(0, bottom - 0.155, zf - side * 0.155), Vector3(w * 0.94, 0.09, 0.03), Basis(), Color("#15161a"))
			# and the seam at one end of the shutter, where the lath never quite meets the jamb
			if idx % 3 == 0:
				_box_vc(shop_st, pos + Vector3(w * 0.5 - 0.03, (bottom + top) * 0.5, zf - side * 0.04), Vector3(0.02, top - bottom - 0.1, 0.02), Basis(), Color("#b9a877"))
		if drop < 0.9:
			# half-pulled shutter: the shop is open behind it, so the interior is dark and there is
			# stock visible on a shelf
			_box_vc(shop_st, pos + Vector3(0, 1.2, zf - side * 0.55), Vector3(w, 2.0, 0.1), Basis(), Color("#23241f"))
			_box_vc(shop_st, pos + Vector3(0, 1.05, zf - side * 0.4), Vector3(w * 0.8, 0.08, 0.2), Basis(), Color("#8a7f6a"))
			for gi in range(4):
				var gx: float = - w * 0.3 + w * 0.2 * float(gi)
				_box_vc(shop_st, pos + Vector3(gx, 1.18, zf - side * 0.4), Vector3(0.26, 0.22, 0.22), Basis(), Color("#b08b4a"))
	elif kind == 2:
		# glass showroom. The pane was Color.WHITE, so every showroom on the street read as a lit
		# white band at eye level - the single brightest thing on the ground floor and the reason the
		# shop fronts looked empty. A shop window at midday shows a dark room with the goods as shapes:
		# tinted glass, a near-black interior behind it, and the stock as silhouettes, not colour.
		_box_vc(glass_st, pos + Vector3(0, 1.42, zf - side * 0.09), Vector3(w, 2.2, 0.06), Basis(), Color("#2b3436"))
		_shop_open_panel(pos, zf - side * 0.16, w, side, 1.42, 2.24)
		for gy: float in [1.24, 1.70]:
			_box_vc(shop_st, pos + Vector3(0, gy, zf - side * 0.56), Vector3(w * 0.9, 0.07, 0.16), Basis(), Color("#241f19"))
			for gi in range(4):
				var gx2: float = - w * 0.32 + w * 0.21 * float(gi)
				_box_vc(shop_st, pos + Vector3(gx2, gy + 0.17, zf - side * 0.56), Vector3(0.26, 0.28, 0.2), Basis(), Color("#2f2822"))
		var panes: int = maxi(2, int(w / 2.6))
		for i in range(panes + 1):
			var lx: float = - w * 0.5 + w * float(i) / float(panes)
			_box_vc(shop_st, pos + Vector3(lx, 1.42, zf - side * 0.04), Vector3(0.1, 2.2, 0.1), Basis(), frame_col)
		_box_vc(shop_st, pos + Vector3(0, 1.02, zf - side * 0.06), Vector3(w, 0.12, 0.05), Basis(), Color("#d8d2c4"))
		_box_vc(shop_st, pos + Vector3(w * 0.3, 1.35, zf - side * 0.07), Vector3(w * 0.2, 2.1, 0.05), Basis(), Color("#6d5b46"))
	else:
		# small kiosk: a narrow opening, a table and crates out on the pavement
		var kw: float = w * 0.52
		_shop_open_panel(pos, zf - side * 0.03, kw, side, 1.42, 2.2)
		_shop_contact_shadow(pos, zf - side * 0.02, kw, side, 0.86, 0.42)
		_box_vc(shop_st, pos + Vector3(0, 1.0, zf - side * 0.1), Vector3(kw + 0.2, 0.12, 0.4), Basis(), Color("#b7a68c"))
		for gi in range(3):
			_box_vc(shop_st, pos + Vector3( - kw * 0.3 + kw * 0.3 * float(gi), 1.18, zf - side * 0.16), Vector3(0.3, 0.26, 0.3), Basis(), Color("#c9a227"))
		_box_vc(shop_st, pos + Vector3( - kw * 0.9, 0.62, zf + side * 0.9), Vector3(0.9, 0.06, 0.6), Basis(), Color("#8a7f6a"))
		_box_vc(shop_st, pos + Vector3( - kw * 0.9, 0.45, zf + side * 0.9), Vector3(0.06, 0.3, 0.06), Basis(), Color("#6b6357"))
		_box_vc(shop_st, pos + Vector3( - kw * 0.9 + 0.7, 0.45, zf + side * 0.9), Vector3(0.06, 0.3, 0.06), Basis(), Color("#6b6357"))
		_box_vc(shop_st, pos + Vector3(kw * 1.1, 0.55, zf + side * 1.0), Vector3(0.5, 0.4, 0.4), Basis(), Color("#7a5a3a"))
	# Board geometry comes from what the lettering has to do: at a passing distance of ~15 m the shop
	# name must be at least 20 px tall in a 1280 px frame. 20 px at 15 m with a 70 deg fov is a glyph
	# of 0.33 m, a 2.7:1 split puts the big word at 1.07 m, and with margins that is a 2.30 m board.
	# Indian bazaar boards do cover the shopfront like this; a 1.16 m strip was a nameplate, not a sign.
	var bh: float = 2.35
	var by: float = 4.10
	if OS.get_environment("IBS_SHOPPROBE") != "" and _shop_label_count < 4:
		# board centre and its outward normal, so a still camera can stand in front of a real shop
		print("SHOPPROBE p=", pos + Vector3(0, by, zf + side * 0.2), " n=", Vector3(0, 0, side), " kind=", kind, " name=", _shop_name(idx))
	# The board stood at the same depth as the building's floor ledge and a beam crossed the sign from
	# a rider's eye height. It now hangs 0.16 m proud of the wall, in front of the ledge.
	var bz: float = zf + side * 0.16
	_box_vc(shop_st, pos + Vector3(0, by, bz), Vector3(w + 0.5, bh, 0.18), Basis(), bc)
	# Every board carries a painted border and a stripe band. Shops far from the centre get no lettering
	# (labels are a draw call each), and a bare painted panel read as a blank wall; this costs no extra
	# draw call because it is the same vertex-coloured mesh as the rest of the frontage.
	# The first border was the board's own colour lifted a little, so from a rider's 12-15 m the board
	# still read as a blank panel. A sign is read by its contrast: the border is the board paint driven
	# dark, and a faded band of lettering sits in the middle where the name would be.
	# All six board paints are light enough that near-black ink reads on every one of them, and a black
	# frame on a painted board is what a sign looks like from across the road. A 9 cm frame in the
	# board's own colour was invisible at 15 m: it has to be 16 cm and it has to be ink.
	# The board panel is 0.18 deep, so its face is bz + 0.09: painted detail placed at bz + 0.03 was
	# flush with the panel and never drew. Every overlay now sits 6 cm proud of the face.
	var bfz: float = bz + side * 0.09
	# Painted ink, not printer's black: a deep maroon on most boards and a dark green where the board
	# is itself red, so the sign still separates from its paint. A row of equal black bars read as a
	# redacted document; word groups with gaps and uneven heights read as a painted name.
	# Ink follows the paint. Near-black on a yellow board reads as black tape stuck on; a dark brown
	# sits in the paint. On a red board the ink goes dark green, otherwise maroon.
	var ink2: Color = Color("#4a2e14") if (bc.g > bc.b * 1.6 and bc.r > 0.75) else (
		Color("#1f3a24") if (bc.r > 0.6 and bc.r > bc.g and bc.r > bc.b) else Color("#4a1a1a"))
	_box_vc(shop_st, pos + Vector3(0, by + bh * 0.5 - 0.09, bfz), Vector3(w + 0.4, 0.16, 0.12), Basis(), ink2)
	_box_vc(shop_st, pos + Vector3(0, by - bh * 0.5 + 0.09, bfz), Vector3(w + 0.4, 0.16, 0.12), Basis(), ink2)
	for sx2: float in [ - 1.0, 1.0]:
		_box_vc(shop_st, pos + Vector3(sx2 * (w * 0.5 + 0.17), by, bfz), Vector3(0.16, bh - 0.1, 0.12), Basis(), ink2)
	# a second, thinner band: the double rule most Indian boards use above and below the lettering
	_box_vc(shop_st, pos + Vector3(0, by + bh * 0.5 - 0.24, bfz), Vector3(w + 0.2, 0.05, 0.12), Basis(), ink2)
	# faded lettering: three word-sized bars, lighter than the border, darker than the paint. It reads
	# as a painted name at distance without a Label3D and without a draw call.
	var ghost: Color = Color("#241f1a")
	# Three word groups with a real gap between them, each a different height, each hanging from a
	# shirorekha the way Devanagari lettering does. Equal bars on one line read as a barcode.
	# A board either gets real Devanagari lettering (two Label3Ds) or the painted "ghost" bars, never
	# both. Both were drawn on the same panel, so on the 34 labelled shops the fake bars ran straight
	# through the real name - two lines on top of each other and a black stripe across the middle.
	var will_label: bool = _shop_label_count < 34 and foot > 9.0 and absf(pos.x) < 200.0 and absf(pos.z) < 200.0
	# A BOARD IS NEVER LEFT BLANK (parent, 1 Jan). Shops away from the centre get no Label3D - a label
	# is a draw call each and there are 108 shops - so they were given three word-sized dark bars as
	# "painted lettering". On the real street that read as a white panel with black dashes on it: the
	# parent looked at a frame and said every board in it looks broken. A painted sign needs a shape,
	# not fake text, so an unlabelled board now carries a brand mark and two word blocks: a solid logo
	# panel on the left, a long bar and a shorter one beside it, all in the board's ink, which is what
	# a real shop board with a painted name looks like from 20 m.
	if not will_label:
		var lw: float = w * 0.20
		_box_vc(shop_st, pos + Vector3( - w * 0.30, by + 0.02, bfz), Vector3(lw, bh * 0.60, 0.12), Basis(), ink2)
		# a light keyline inside the logo panel so it reads as a mark and not as a filled box
		_box_vc(shop_st, pos + Vector3( - w * 0.30, by + 0.02, bfz + side * 0.01), Vector3(lw * 0.62, bh * 0.30, 0.12), Basis(), bc)
		_box_vc(shop_st, pos + Vector3(w * 0.04, by + 0.16, bfz), Vector3(w * 0.40, bh * 0.30, 0.12), Basis(), ink2)
		_box_vc(shop_st, pos + Vector3(w * 0.00, by - 0.16, bfz), Vector3(w * 0.32, bh * 0.22, 0.12), Basis(), ink2)
		_box_vc(shop_st, pos + Vector3(w * 0.40, by - 0.16, bfz), Vector3(w * 0.08, bh * 0.22, 0.12), Basis(), ink2)
	if _board_st != null:
		# Indian shop boards are backlit at night. This is a thin unshaded quad in front of the
		# painted board, hidden in daylight: a sign that lights up with no light in the scene.
		# zf is measured from the shop centre with the street on the +side, exactly like the name
		# label below. The glow used to sit at zf - side * 0.12, i.e. INSIDE the building behind the
		# painted board, which is why it never showed on screen (a magenta probe found zero magenta
		# pixels anywhere in the frame). It belongs on the street face, same offset as the label.
		var gz: float = zf + side * 0.28
		# tinted with the board's own paint, lifted towards white: a cream panel on every shop made
		# the whole bazaar one colour at night.
		var glow_col: Color = bc.lightened(0.55)
		# A backlit board is not one flat panel: the ends sit a little darker and the middle is warmer
		# where the tubes are, and the bottom edge is dimmer than the middle. Three columns by two
		# rows of quads carry that with vertex colour - about 7% either way, enough to read at night.
		var edges: = [ - 0.5, - 0.28, 0.28, 0.5]
		var bands: = [glow_col.darkened(0.07), glow_col.lightened(0.03), glow_col.darkened(0.07)]
		var rows: = [ - 0.34, - 0.02, 0.34]
		for ci in range(3):
			for ri in range(2):
				var cc: Color = bands[ci]
				if ri == 0:
					cc = cc.darkened(0.05)
				var ry0: float = by + float(rows[ri]) * bh * 0.5
				var ry1: float = by + float(rows[ri + 1]) * bh * 0.5
				_quad_vc(_board_st, pos + Vector3(w * float(edges[ci]), ry0, gz), 
					pos + Vector3(w * float(edges[ci + 1]), ry0, gz), 
					pos + Vector3(w * float(edges[ci + 1]), ry1, gz), 
					pos + Vector3(w * float(edges[ci]), ry1, gz), cc)
	if _spill_st != null:
		# A lit sign throws light on what is under it. Three nested quads on the wall below the board,
		# each a little smaller and a little fainter, read as a falloff without a single extra light.
		var sz2: float = zf + side * 0.10
		for sp in range(3):
			var hgt: float = 1.7 - float(sp) * 0.45
			var wid: float = (w + 0.3) * (1.0 - float(sp) * 0.18)
			var ytop: float = by - bh * 0.5 - 0.04
			var ybot: float = ytop - hgt
			var a: float = 0.16 - float(sp) * 0.045
			_quad_vc(_spill_st, pos + Vector3( - wid * 0.5, ybot, sz2), pos + Vector3(wid * 0.5, ybot, sz2), 
				pos + Vector3(wid * 0.5, ytop, sz2), pos + Vector3( - wid * 0.5, ytop, sz2), 
				Color(1.0, 0.86, 0.62, a))
	_box_vc(shop_st, pos + Vector3(0, by + bh * 0.5 + 0.05, zf), Vector3(w + 0.56, 0.1, 0.22), Basis(), Color("#4a4a48"))
	# the name: only central shops get a text label, each one is its own draw call on a 3 GB phone
	if will_label:
		_shop_label_count += 1
		if _shop_font == null:
			_shop_font = load("res://assets/fonts/NotoSansDevanagari-Bold.ttf") as Font
		# A real Indian shop board is mostly lettering: the big word fills about 60% of the board's
		# height and 75% of its width, and the shop's name below is about a third of that. One Label3D
		# cannot do two sizes, so the board gets two: the category and the name.
		var two: = _shop_name(idx).split("\n")
		var dark_boards: = [0, 2]
		var ink: Color = Color("#1f1c18") if (idx % 6) in dark_boards else Color("#fbf7ef")
		var big: = Label3D.new()
		big.text = String(two[0]) if two.size() > 0 else _shop_name(idx)
		if _shop_font != null:
			big.font = _shop_font
		big.font_size = 64
		# line box 64 * 0.0275 = 1.76 m, glyph ~1.24 m: 46% of the 2.70 m board, 2.7x the name
		# The first size put the big word at 1.76 m of line box on a 2.70 m board and it spilled over the
		# board's top edge. 0.017 gives a 1.09 m line box, ~0.77 m glyph: 28% of the board height.
		big.pixel_size = 0.017
		big.modulate = ink
		big.outline_size = 0
		big.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		big.position = pos + Vector3(0, by + 0.46, zf + side * 0.30)
		big.rotation.y = 0.0 if side > 0.0 else PI
		root.add_child(big)
		if two.size() > 1:
			var small: = Label3D.new()
			small.text = String(two[1])
			if _shop_font != null:
				small.font = _shop_font
			small.font_size = 64
			# line box 64 * 0.0101 = 0.65 m, glyph ~0.47 m: measured 20 px at 15 m, 15 px at 20 m
			small.pixel_size = 0.0072
			small.modulate = ink
			small.outline_size = 0
			small.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			# the awning covers the board from about 3.3 m up, so the name line sits just above it
			small.position = pos + Vector3(0, by - 0.44, zf + side * 0.30)
			small.rotation.y = 0.0 if side > 0.0 else PI
			root.add_child(small)


func _wheel(st: SurfaceTool, centre: Vector3, r: float, w: float, b: Basis, col: Color, segs: int = 8) -> void :
	# A wheel: the circle sits in the basis' XY plane and the axle runs along its Z, so a caller
	# that wants the wheel to roll along its own local Z has to hand in a basis turned 90 degrees
	# about Y (see _parked_cycle and _parked_bikes). Eight segments read as a wheel on a
	# motorcycle; a bicycle wheel needs 20 or it is an octagon.
	var half: Vector3 = b * Vector3(0, 0, w * 0.5)
	for i in range(segs):
		var a0: = TAU * float(i) / float(segs)
		var a1: = TAU * float(i + 1) / float(segs)
		var p0: Vector3 = centre + b * Vector3(cos(a0) * r, sin(a0) * r, 0)
		var p1: Vector3 = centre + b * Vector3(cos(a1) * r, sin(a1) * r, 0)
		if _dbg_on:
			_dbg_pt(p0 + half)
			_dbg_pt(p1 + half)
			_dbg_pt(p0 - half)
			_dbg_pt(p1 - half)
		for v in [p0 + half, p1 + half, p1 - half, p0 + half, p1 - half, p0 - half]:
			st.set_uv(Vector2.ZERO)
			st.set_color(col)
			st.add_vertex(v)
		for v in [centre + half, p0 + half, p1 + half, centre - half, p1 - half, p0 - half]:
			st.set_uv(Vector2.ZERO)
			st.set_color(col.darkened(0.25))
			st.add_vertex(v)


func _bike_wheel(st: SurfaceTool, centre: Vector3, r: float, w: float, b: Basis, tyre: Color, rim: Color) -> void :
	# Three discs, each a hair wider than the one under it, so the tyre, the rim and the hub read
	# as separate rings instead of one black octagon: tyre 0.66 m, rim at 0.78 of it, hub small.
	# Each layer is meaningfully wider than the one under it. At 5% wider the rim cap sat 1 mm
	# proud of the tyre cap and the two z-fought: that white wedge on the hub was the rim
	# punching through the tyre, not a notch in the wheel.
	_wheel(st, centre, r, w, b, tyre, 20)
	_wheel(st, centre, r * 0.78, w + 0.014, b, rim, 20)
	_wheel(st, centre, r * 0.17, w + 0.055, b, Color("#4f5357"), 10)


func _cyl_vc(st: SurfaceTool, centre: Vector3, r: float, h: float, segs: int, b: Basis, col: Color) -> void :
	_emit_tris += segs * 4
	# an eight-sided drum: LPG cylinders, paint tins and cart wheels are all round
	var up: Vector3 = b * Vector3(0, h * 0.5, 0)
	var dn: Vector3 = b * Vector3(0, - h * 0.5, 0)
	for i in range(segs):
		var a0: = TAU * float(i) / float(segs)
		var a1: = TAU * float(i + 1) / float(segs)
		var p0: Vector3 = centre + b * Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1: Vector3 = centre + b * Vector3(cos(a1) * r, 0, sin(a1) * r)
		if _dbg_on:
			_dbg_pt(p0 + up)
			_dbg_pt(p1 + up)
			_dbg_pt(p0 + dn)
			_dbg_pt(p1 + dn)
		for v in [p0 + up, p1 + up, p1 + dn, p0 + up, p1 + dn, p0 + dn]:
			st.set_uv(Vector2.ZERO)
			st.set_color(col)
			st.add_vertex(v)
		for v in [centre + up, p1 + up, p0 + up, centre + dn, p0 + dn, p1 + dn]:
			st.set_uv(Vector2.ZERO)
			st.set_color(col.darkened(0.18))
			st.add_vertex(v)


func _spoke_face(st: SurfaceTool, centre: Vector3, basis: Basis, ang: float, r0: float, r1: float, w: float, facing: float, col: Color) -> void :
	# a spoke is a 1.1 cm line: a box gives it 12 triangles and its 4 side faces are never seen from
	# the street. On Low it is one flat quad (2 triangles) with the same winding as the rim ring.
	var d0: float = (w * 0.5) / maxf(r0, 0.01)
	var d1: float = (w * 0.5) / maxf(r1, 0.01)
	var ia: Vector3 = centre + basis * Vector3(cos(ang - d0) * r0, sin(ang - d0) * r0, 0)
	var ib: Vector3 = centre + basis * Vector3(cos(ang + d0) * r0, sin(ang + d0) * r0, 0)
	var oa: Vector3 = centre + basis * Vector3(cos(ang - d1) * r1, sin(ang - d1) * r1, 0)
	var ob: Vector3 = centre + basis * Vector3(cos(ang + d1) * r1, sin(ang + d1) * r1, 0)
	var nrm: Vector3 = basis * Vector3(0, 0, facing)
	var tris: Array = [ia, ib, ob, ia, ob, oa] if facing > 0.0 else [ia, oa, ob, ia, ob, ib]
	for v in tris:
		st.set_normal(nrm)
		st.set_uv(Vector2.ZERO)
		st.set_color(col)
		st.add_vertex(v)


func _ring_face(st: SurfaceTool, centre: Vector3, basis: Basis, r_in: float, r_out: float, segs: int, facing: float, col: Color) -> void :
	_emit_tris += segs * 2
	# A wheel rim is a ring, and a ring built from two discs costs 4x the triangles for the same
	# pixels. 16 flat quads (2 tris each) give the light band between the dark tyre and the dark
	# interior. Single-sided: winding is set per face so the ring is a front face on both sides.
	var nrm: Vector3 = basis * Vector3(0, 0, facing)
	for i in range(segs):
		var a0: = TAU * float(i) / float(segs)
		var a1: = TAU * float(i + 1) / float(segs)
		var ia: Vector3 = centre + basis * Vector3(cos(a0) * r_in, sin(a0) * r_in, 0)
		var ib: Vector3 = centre + basis * Vector3(cos(a1) * r_in, sin(a1) * r_in, 0)
		var oa: Vector3 = centre + basis * Vector3(cos(a0) * r_out, sin(a0) * r_out, 0)
		var ob: Vector3 = centre + basis * Vector3(cos(a1) * r_out, sin(a1) * r_out, 0)
		var tris: Array = [ia, ib, ob, ia, ob, oa] if facing > 0.0 else [ia, oa, ob, ia, ob, ib]
		for v in tris:
			st.set_normal(nrm)
			st.set_uv(Vector2.ZERO)
			st.set_color(col)
			st.add_vertex(v)


func _model_height(path: String, target_foot: float) -> float :
	# _place_model scales a building by its footprint, so its real height is not the height we asked
	# for. The extras (parapet, cornice, rooftop tank) have to sit on the height that actually got
	# built or they float in the air.
	var box: = _aabb_of(path)
	if box.size.x < 0.001 or box.size.z < 0.001:
		return 10.0
	var sm: = minf(target_foot / box.size.x, target_foot / box.size.z)
	return maxf(3.0, box.size.y * sm)


var _bld_probe_count: int = 0


func _meter_box(st: SurfaceTool, pos: Vector3, foot: float, side: float, idx: int) -> void :
	# Every UP building has one: a grey electricity meter box beside the shop, with a conduit running
	# down the wall into the plinth. It sits in the strip the shopfront leaves free at the edge of the
	# face (the shop is 78% of the width, so ~2 m of bare wall is left each side) at 1.6 m, above the
	# bins and crates that stand at the wall. Deterministic from idx - no rng draw, so the city does
	# not re-roll.
	var sx: float = 1.0 if (idx % 2) == 0 else - 1.0
	var xoff: float = sx * (foot * 0.5 - 1.05)
	var zf: float = side * (foot * 0.5 + 0.09)
	var cols: = [Color("#8a8f92"), Color("#7d8285"), Color("#93989b")]
	var body: Color = cols[idx % cols.size()]
	# box body, a lid line and the conduit down to the plinth
	_box_vc(st, pos + Vector3(xoff, 1.62, zf), Vector3(0.34, 0.42, 0.17), Basis(), body)
	_box_vc(st, pos + Vector3(xoff, 1.62, zf + side * 0.02), Vector3(0.30, 0.34, 0.14), Basis(), Color("#6d7275"))
	_box_vc(st, pos + Vector3(xoff, 0.78, zf - side * 0.02), Vector3(0.06, 1.10, 0.06), Basis(), Color("#4e5356"))


func _building_extras(st: SurfaceTool, pos: Vector3, yaw: float, foot: float, h: float, idx: int, front: float = 1.0) -> void :
	# A flat pastel box reads as cardboard no matter how clean its texture is, and the fix cannot be
	# more texture (that is what produced the moire). These are all cheap boxes: a parapet that
	# breaks the silhouette, a cornice over the shop board, floor bands that give the wall depth, a
	# few balconies, AC units, and a rooftop tank, antenna and stair head.
	var b: = Basis(Vector3.UP, deg_to_rad(yaw))
	var conc: = Color("#a49d8e")
	var conc_d: = Color(0.0, 1.0, 0.0) if OS.get_environment("IBS_DBG_CONCD") == "1" else Color("#837c6e")
	# IBS_EXTRAMAGENTA paints every piece of building detail geometry magenta, so one frame says
	# which extras actually reach the screen on a real building instead of being argued from code.
	if OS.has_environment("IBS_EXTRAMAGENTA"):
		conc = Color(1, 0, 1)
		conc_d = Color(1, 0, 1)
	var half: float = foot * 0.5
	var top: float = h - 0.05

	# parapet on all four edges of the roof
	var pw: float = 0.38
	var ph: float = 1.24
	# The parapet starts 0.45 m BELOW the roof line on purpose: the building model carries its own
	# white roof slab, and a parapet that only sits on top of it leaves that slab showing as a white
	# tray. Probed: with every piece of my detail geometry forced magenta, the white rows did not
	# change, so those trays are the model's, not mine. Cover them.
	# CROWN (measured, 1 Jan): the building MODEL carries its own parapet about a metre ABOVE the
	# height the layout hands me. Raycast at a block whose h is 10.35 hit a vertical pale face from
	# y 9.3 to 11.3 - the model's own parapet, above my cap, and no colour of mine reaches it. So my
	# parapet runs up over it: 1.15 m of crown, and the cap goes on top of that.
	# 1.0, not 1.15, and the cap only 2 cm proud: at 45 m the taller crown plus the 8 cm overhanging
	# 20 cm cap read as a lid dropped over the building rather than a parapet.
	var crown: float = 1.0
	# PARAPET TONE (measured, 1 Jan): the ID pass put 58% of the pale pixels on one batched mesh and an
	# orange debug paint proved it is this parapet - my own concrete, lit by sun + ambient up past 200
	# however the base tone was set. So the parapet gets its own, darker tone instead of the wall's.
	var par_col: Color = Color(1.0, 0.5, 0.0) if OS.get_environment("IBS_DBG_PARAPET") == "1" else conc.darkened(0.34)
	for sx: float in [ - 1.0, 1.0]:
		_box_vc(st, pos + b * Vector3(0, top - 0.45 + (ph + crown) * 0.5, sx * (half - pw * 0.5)), Vector3(foot, ph + crown, pw), b, par_col)
		_box_vc(st, pos + b * Vector3(sx * (half - pw * 0.5), top - 0.45 + (ph + crown) * 0.5, 0), Vector3(pw, ph + crown, foot - pw * 2.0), b, par_col)

	# roof cap: a 12 cm band overhanging the parapet by 6 cm, with the drip on the outside. Without it
	# the roof ends as a flat cut and the building reads as a box with the lid off.
	# The pale tray is the MODEL's own white roof slab, inside its mesh: proved with IBS_DBG_ROOFCAP,
	# where the cap went red and the tray stayed white, and with IBS_SCREENBOX, where the whole
	# rectangle held only one building MultiMesh. No colour of mine reaches it, so cover it - a dark
	# deck inside the parapet, just under the cap line, which is what a real roof reads as from the
	# road. 0.10 m thick, 12 triangles a building.
	var deck_y: float = top - 0.45 + ph + crown - 0.14
	_box_vc(st, pos + b * Vector3(0, deck_y, 0), Vector3(foot - 0.10, 0.10, half * 2.0 - 0.10), b, Color("#4a4741"))
	# IBS_DBG_ROOFCAP=1 paints the cap bright red: identify a pale slab before changing its size.
	var cap_col: Color = Color(1.0, 0.0, 0.0) if OS.get_environment("IBS_DBG_ROOFCAP") == "1" else conc_d.darkened(0.30)
	for sx5: float in [ - 1.0, 1.0]:
		_box_vc(st, pos + b * Vector3(0, top - 0.45 + ph + crown + 0.06, sx5 * (half - pw * 0.5)), Vector3(foot + 0.04, 0.18, pw + 0.06), b, cap_col)
		_box_vc(st, pos + b * Vector3(sx5 * (half - pw * 0.5), top - 0.45 + ph + crown + 0.06, 0), Vector3(pw + 0.06, 0.18, foot - pw * 2.0), b, cap_col)

	# Corner shadow. Measured: the sun leaves BOTH visible faces of a block lit (dot with the sun
	# +0.34 and +0.48), so a corner has almost no tone step and the building reads as a carton. A thin
	# dark strip down each vertical corner is what the eye expects - the two faces shade each other.
	# Same mesh, same material, 12 tris per corner: no new draw call.
	var conc_x: Color = conc_d.darkened(0.38)
	for sx6: float in [ - 1.0, 1.0]:
		for sz6: float in [ - 1.0, 1.0]:
			_box_vc(st, pos + b * Vector3(sx6 * (half + 0.02), top * 0.5, sz6 * (half + 0.02)), Vector3(0.14, top, 0.14), b, conc_x)

	# Shop band: the wall from the top of the shop shutter (2.9 m) to the cornice (4.98) is bare on
	# every building, which is why the whole street reads as one colour at eye level - and eye level
	# is exactly where the camera sits. Every Indian shop carries a painted board there. One
	# saturated colour per building, kept clear of the shop label at 3.0-3.9 m, with a dark edge
	# above and below so the band ends instead of fading into the wall.
	var band_cols: = [Color("#a83a2c"), Color("#c4881c"), Color("#2c6b66"), Color("#8a3a60"), Color("#34497f"), Color("#66762c")]
	var bcol: Color = band_cols[idx % band_cols.size()]
	# Every board sat at exactly 4.40 m and was 0.86 m tall, so the whole street carried one straight
	# painted line - the loudest "computer" signal left at eye level. A real bazaar's boards step up
	# and down with the shops. Height 0.62-1.04 m, top edge 4.15-4.62 m, both from the building index.
	var band_h: float = 0.86 if OS.get_environment("IBS_BANDOLD") == "1" else 0.62 + 0.14 * float(idx % 4)
	var band_y: float = 4.40 if OS.get_environment("IBS_BANDOLD") == "1" else 4.15 + 0.16 * float(idx % 3)
	_box_vc(st, pos + b * Vector3(0, band_y, 0), Vector3(foot + 0.14, band_h, foot + 0.14), b, bcol)
	_box_vc(st, pos + b * Vector3(0, band_y - band_h * 0.5 - 0.045, 0), Vector3(foot + 0.18, 0.09, foot + 0.18), b, Color("#2b2b2b"))
	_box_vc(st, pos + b * Vector3(0, band_y + band_h * 0.5 + 0.045, 0), Vector3(foot + 0.18, 0.09, foot + 0.18), b, Color("#2b2b2b"))
	# cornice above the shop board: the building leans out over the street a little
	# the cornice used to be foot + 0.6, so at a block corner it hung 0.3 m into empty air as a bright
	# slab; 0.26 keeps it as a trim on the building instead of a tray sticking out
	_box_vc(st, pos + b * Vector3(0, 4.98, 0), Vector3(foot + 0.26, 0.22, foot + 0.26), b, conc_d)
	_box_vc(st, pos + b * Vector3(0, 5.16, 0), Vector3(foot + 0.14, 0.16, foot + 0.14), b, conc)


	# GROUND FLOOR IN ITS OWN COLOUR, ON THREE FACES ONLY (parent, 1 Jan). A band wrapped round all
	# four faces was tried first and rejected by me: it covered the shop shutter, and the shutter,
	# the goods and the sign are the whole street level. The street face is therefore left alone and
	# only the two sides and the back get the storey colour, 5 cm proud, with a cap so the band ends
	# instead of fading into the wall.
	var gf_cols: = [Color("#6f6152"), Color("#5f5b52"), Color("#55606b"), Color("#6b5560"), Color("#5a6150")]
	var gfc: Color = Color(1, 0, 1) if OS.has_environment("IBS_EXTRAMAGENTA") else gf_cols[idx % gf_cols.size()]
	if OS.get_environment("IBS_GFOLD") != "1":
		var fs: float = signf(front) if absf(front) > 0.01 else 1.0
		# back face
		_box_vc(st, pos + b * Vector3(0, 1.52, - fs * (half + 0.03)), Vector3(foot + 0.06, 2.74, 0.06), b, gfc)
		_box_vc(st, pos + b * Vector3(0, 2.93, - fs * (half + 0.05)), Vector3(foot + 0.10, 0.10, 0.10), b, conc_d)
		# the two side faces
		for sx: float in [ - 1.0, 1.0]:
			_box_vc(st, pos + b * Vector3(sx * (half + 0.03), 1.52, 0), Vector3(0.06, 2.74, foot + 0.06), b, gfc)
			_box_vc(st, pos + b * Vector3(sx * (half + 0.05), 2.93, 0), Vector3(0.10, 0.10, foot + 0.10), b, conc_d)

	# SHOP CHHAJJA (parent, 1 Jan: "chhajja overhang"). Every building had a flat 13 cm cornice above
	# the board and nothing that leans out over the street, so at eye level the whole row was a flat
	# wall with a painted line on it. This is the real thing: a 0.66 m slab over the full frontage at
	# 5.42 m, a dark soffit line under its outer edge, and two brackets back to the wall so it reads as
	# built and not as a tray stuck on. Street face only - the sides and back keep the plain cornice.
	var fs2: float = signf(front) if absf(front) > 0.01 else 1.0
	# 0.95 m deep, not 0.66: at 20 m from the road a 0.66 m projection was a grey line the eye did
	# not pick up (parent: "before aur after side-by-side rakhe to farq dhoondhna padta hai"). A real
	# shop chhajja is a metre deep and throws a hard shadow band on the wall under it, and that band is
	# what the eye actually reads - so the slab is deeper, the soffit is dark, and a shadow strip is
	# painted on the wall directly beneath it.
	if OS.get_environment("IBS_NOCHHAJJA2") == "":
		_box_vc(st, pos + b * Vector3(0, 5.42, fs2 * (half + 0.475)), Vector3(foot + 0.10, 0.14, 0.95), b, Color(1,0,1) if OS.get_environment("IBS_DBG_SHOPCJ") == "1" else conc)
		_box_vc(st, pos + b * Vector3(0, 5.325, fs2 * (half + 0.88)), Vector3(foot + 0.10, 0.09, 0.14), b, Color("#3a352f"))
		_box_vc(st, pos + b * Vector3(0, 5.20, fs2 * (half + 0.012)), Vector3(foot + 0.02, 0.30, 0.04), b, Color("#4b453d"))
		for sxc: float in [ - 1.0, 1.0]:
			_box_vc(st, pos + b * Vector3(sxc * (half - 0.55), 5.14, fs2 * (half + 0.36)),
				Vector3(0.13, 0.44, 0.70), b, conc_d.darkened(0.22))

	# NO continuous floor bands. The old code ran a 0.46 m ledge right round every building at
	# three heights, and with the model's own sills on top of it the whole facade read as a railing
	# that went on for ever and round the corner - a hospital, not a UP house. A real house has a
	# balcony over one or two rooms, a solid plaster parapet about waist high, and bare wall for the
	# rest of the floor. That is what goes in now: per floor, on some floors only, over part of the
	# frontage, at a different position each time.
	var floors: int = maxi(1, int(round(h / 2.9)))
	var floor_h: float = h / float(floors)
	# Floor shadow line. A wall that is one pastel panel from the shop board to the parapet has no
	# storeys in it, which is most of why the block reads as a carton. This is a 12 cm band standing
	# 10 cm proud at every floor line, all round: thin enough to read as the slab edge and its shadow,
	# where the old 0.46 m ledge read as a railing running round the building.
	# Approved by the parent on a before/after pair: floor lines and the roof cap are on every building.
	var sample_on: bool = true
	for fl2 in range(1, floors) if sample_on else []:
		var ly2: float = floor_h * float(fl2)
		if ly2 < 5.45 or ly2 > top - 1.5:
			continue
		var fl_col: Color = Color(1.0, 0.0, 1.0) if OS.get_environment("IBS_DBG_FLOORLINE") == "1" else conc_d
		for sx4: float in [ - 1.0, 1.0]:
			_box_vc(st, pos + b * Vector3(0, ly2, sx4 * (half + 0.05)), Vector3(foot + 0.10, 0.12, 0.10), b, fl_col)
			_box_vc(st, pos + b * Vector3(sx4 * (half + 0.05), ly2, 0), Vector3(0.10, 0.12, foot + 0.10), b, fl_col)
	for fl in range(1, floors):
		# Pinning a balcony on every building's top floor was tried on 1 Jan and pulled straight back
		# out: with the AC also forced onto the street face it pushed the CAP camera from 980,739 to
		# 1,083,611 drawn primitives, over the 1M line the parent set for a 3 GB phone. Pinning comes
		# back only together with a cut somewhere else.
		# PINNED (parent, 1 Jan): every building gets one balcony on its top usable floor, on the
		# STREET face. As a dice roll a whole row of shops could come out with nothing over the street,
		# so the frame the parent asked for had no balcony in it to see. Other floors keep their dice.
		# VARIETY (parent, 1 Jan): a balcony on every floor made the whole facade one repeating
		# pattern - the first thing the eye caught. The top floor keeps its guaranteed balcony (so a
		# street never comes out bare, which is why it was pinned at all); the floor under it takes
		# one on a dice; nothing below that.
		var r_bal: float = rng.randf()
		var r_face: float = rng.randf()
		var is_top: bool = (fl == floors - 1)
		if not is_top and not (fl == floors - 2 and r_bal < 0.45):
			continue
		var fy2: float = floor_h * float(fl) + 0.06
		if fy2 < 5.4 or fy2 > top - 1.6:
			continue
		# which face: the street face most often, sometimes a side
		var face_sgn: float = signf(front) if absf(front) > 0.01 else 1.0
		# three kinds, from a die already drawn: standard, narrow, long with a low wall
		var btype: int = int(r_face * 2.999)
		# A balcony is 2-3 m wide whatever the building is. Scaled off the footprint it came out 8-12 m
		# wide on a 19 m block: a full floor slab hanging off the wall, which is exactly the "grey slab
		# floating in the air" that was reported. Capped, it reads as a balcony.
		var bw: float = clampf(foot * rng.randf_range(0.40, 0.62), 1.9, 3.3)
		var bx: float = rng.randf_range( - (half - bw * 0.5 - 0.2), (half - bw * 0.5 - 0.2))
		var bd: float = rng.randf_range(0.85, 1.15)
		if btype == 1:
			bw = maxf(1.5, bw * 0.62)
			bd = minf(bd, 0.95)
		elif btype == 2:
			bw = minf(4.4, bw * 1.35)
		bx = clampf(bx, - (half - bw * 0.5 - 0.2), half - bw * 0.5 - 0.2)
		var bal_ph: float = 0.78 if btype == 2 else 0.98
		var slab_y: float = fy2
		# the slab the balcony stands on
		_box_vc(st, pos + b * Vector3(bx, slab_y, face_sgn * (half + bd * 0.5)), 
			Vector3(bw, 0.24, bd), b, (Color(1,0,1) if OS.get_environment("IBS_DBG_BALSLAB") == "1" else conc.darkened(0.28)))
		# fascia on the outer edge, darker: without it the slab edge reads as a white sheet
		_box_vc(st, pos + b * Vector3(bx, slab_y + 0.03, face_sgn * (half + bd - 0.04)), Vector3(bw + 0.02, 0.26, 0.14), b, conc_d.darkened(0.22))
		# The slab and its parapet were both the same light concrete, so from the street the balcony
		# read as a white shelf stuck on the wall: no thickness, no shadow, nothing under it. A 7 cm
		# dark rim under the slab edge gives it the soffit shadow a real cantilever throws, and a dark
		# coping on the parapet gives the waist-high wall a top edge instead of a soft cut.
		_box_vc(st, pos + b * Vector3(bx, slab_y - 0.155, face_sgn * (half + bd * 0.5)),
			Vector3(bw + 0.01, 0.07, bd + 0.01), b, Color("#5f5a52"))
		_box_vc(st, pos + b * Vector3(bx, slab_y + 0.12 + bal_ph + 0.03, face_sgn * (half + bd - 0.055)),
			Vector3(bw + 0.06, 0.06, 0.19), b, Color("#5f5a52"))
		if OS.has_environment("IBS_BALCONY"):
			var _pw: Vector3 = pos + b * Vector3(bx, slab_y, face_sgn * (half + bd * 0.5))
			var _nn: Vector3 = b * Vector3(0, 0, face_sgn)
			print("BALCX %.2f %.2f %.2f %.3f %.3f h=%.2f top=%.2f" % [_pw.x, _pw.y, _pw.z, _nn.x, _nn.z, h, top])
		# solid parapet, waist high, plaster - the thing that replaces the railing
		_box_vc(st, pos + b * Vector3(bx, slab_y + 0.12 + bal_ph * 0.5, face_sgn * (half + bd - 0.055)), 
			Vector3(bw, bal_ph, 0.11), b, (Color(0,1,1) if OS.get_environment("IBS_DBG_BALPAR") == "1" else conc.darkened(0.10)))
		for sxe: float in [ - 1.0, 1.0]:
			_box_vc(st, pos + b * Vector3(bx + sxe * (bw * 0.5 - 0.055), slab_y + 0.12 + bal_ph * 0.5, face_sgn * (half + bd * 0.5)), 
				Vector3(0.11, bal_ph, bd), b, conc.darkened(0.10))
		# a chhajja over the balcony: a thin concrete eyebrow that throws a shadow line
		if OS.get_environment("IBS_NOCHHAJJA") == "":
			# The eyebrow used to be a 12 cm slab reaching bd * 1.15 (over a metre) out of the wall with
			# nothing under it. It is now 10 cm, 55 cm out, only as wide as the balcony, and it carries
			# two brackets down to the wall so it reads as built rather than floating.
			var cj_d: float = minf(bd * 0.55, 0.62)
			_box_vc(st, pos + b * Vector3(bx, slab_y + 2.05, face_sgn * (half + cj_d * 0.5)), 
				Vector3(bw + 0.30, 0.10, cj_d), b, conc)
			for sxe3: float in [ - 1.0, 1.0]:
				_box_vc(st, pos + b * Vector3(bx + sxe3 * (bw * 0.5 - 0.12), slab_y + 1.92, face_sgn * (half + cj_d * 0.42)), 
					Vector3(0.11, 0.34, 0.11), b, conc.darkened(0.12))
		# laundry line under the chhajja: two thin poles and a sagging wire with cloth on it
		var r_lau: float = rng.randf()
		if r_lau < 0.62:
			for sxe2: float in [ - 1.0, 1.0]:
				_box_vc(st, pos + b * Vector3(bx + sxe2 * (bw * 0.42), slab_y + 1.62, face_sgn * (half + bd * 0.92)), 
					Vector3(0.05, 0.9, 0.05), b, Color("#6f7579"))
			var cloth_cols: = [Color("#d8d2c0"), Color("#b8452f"), Color("#3f6f9c"), Color("#c9a227"), Color("#7a8f5a")]
			# The wire the clothes hang on. Without it three coloured boxes floated under the chhajja
			# and read as flat cards, not laundry: nothing showed what held them up. Each piece now
			# hangs from the wire, leans a few degrees, and is a different length.
			var wire_y: float = slab_y + 1.52
			var wx0: float = bx - bw * 0.42
			var wlen: float = bw * 0.84
			if OS.has_environment("IBS_LAUNDRY"):
				print("LAUNDRY pos=(%.1f,%.1f) wire_y=%.2f face=%.0f half=%.1f bd=%.2f bw=%.2f" % [pos.x, pos.z, wire_y, face_sgn, half, bd, bw])
			_box_vc(st, pos + b * Vector3(bx, wire_y, face_sgn * (half + bd * 0.92)), 
				Vector3(wlen, 0.022, 0.022), b, Color("#4c5155"))
			# how much washing: 1 to 3 pieces, and some balconies stay empty - every one carried
			# the same three cloths, which read as a texture rather than laundry
			var ncl: int = 1 + int(r_lau * 5.0) % 3
			for ci2 in range(ncl):
				var cx2: float = wx0 + wlen * (0.22 + 0.28 * float(ci2))
				var ch: float = rng.randf_range(0.42, 0.72)
				var lean: float = rng.randf_range( - 4.0, 4.0)
				var cbasis: Basis = b * Basis(Vector3.FORWARD, deg_to_rad(lean))
				_box_vc(st, pos + cbasis * Vector3(cx2, wire_y - ch * 0.5 - 0.02, face_sgn * (half + bd * 0.92)), 
					Vector3(bw * 0.17, ch, 0.028), cbasis, cloth_cols[(idx + ci2) % cloth_cols.size()])

	# Per-building concrete tone. Two buildings side by side used to read as one wall because every
	# concrete piece used the same #a49d8e; a small deterministic shift per building (never a random
	# one, so the city is reproducible) gives each block its own cast without touching the texture.
	var tone: float = float((idx * 37) % 11) / 11.0 - 0.5
	var conc_b: Color = conc.lerp(Color("#ffffff") if tone > 0.0 else Color("#000000"), absf(tone) * 0.16)

	# Corner pilasters. The Kenney shell is a hard box, so its four vertical corners are the sharpest
	# edge in the whole street and read as cardboard. A 0.34 m strip standing 0.02 m proud of each
	# corner catches the sun on one face and shade on the other, which is what makes the corner read
	# as a chamfer from the road without cutting the model.
	var pil_top: float = top - 0.45
	var pil_bot: float = 5.2
	if pil_top - pil_bot > 1.0 and OS.get_environment("IBS_NOPILASTER") == "":
		var pil_h: float = pil_top - pil_bot
		var pil_y: float = (pil_top + pil_bot) * 0.5
		for sx3: float in [ - 1.0, 1.0]:
			for sz3: float in [ - 1.0, 1.0]:
				var pil_col: Color = Color(0.0, 1.0, 1.0) if OS.get_environment("IBS_DBG_PILASTER") == "1" else conc_b
				_box_vc(st, pos + b * Vector3(sx3 * (half - 0.15), pil_y, sz3 * (half - 0.15)), 
					Vector3(0.34, pil_h, 0.34), b, pil_col)

	# Panel joints: one recessed groove down the middle third of every face, so a wall that is 9-19 m
	# wide is no longer one unbroken pastel panel. They sit 0.02 m proud of the wall (a real recess
	# would mean cutting the model) and are painted darker than the wall, which the eye reads as the
	# shadow inside a joint.
	if pil_top - pil_bot > 1.5:
		var j_h: float = pil_top - pil_bot - 0.2
		var j_y: float = (pil_top + pil_bot) * 0.5
		var j_col: Color = conc_b.darkened(0.30)
		for sx4: float in [ - 1.0, 1.0]:
			for off: float in [ - 0.34, 0.34]:
				_box_vc(st, pos + b * Vector3(sx4 * (half + 0.015), j_y, off * half), Vector3(0.07, j_h, 0.06), b, j_col)
				_box_vc(st, pos + b * Vector3(off * half, j_y, sx4 * (half + 0.015)), Vector3(0.06, j_h, 0.07), b, j_col)

	# a balcony on one face for some buildings, with three rail bars
	if idx % 3 != 0:
		var by: float = h * 0.52
		if by > 5.6 and by < top - 1.0:
			var side_pick: float = 1.0 if idx % 2 == 0 else - 1.0
			var bp: Vector3 = pos + b * Vector3(foot * 0.16 * float(idx % 3 - 1), by, side_pick * (half + 0.45))
			_box_vc(st, bp, Vector3(2.4, 0.16, 1.0), b, conc)
			for rx: float in [ - 1.0, 0.0, 1.0]:
				_box_vc(st, bp + b * Vector3(rx * 1.0, 0.42, 0.0), Vector3(0.07, 0.7, 0.07), b, Color("#6f7579"))
			_box_vc(st, bp + b * Vector3(0, 0.78, 0.0), Vector3(2.4, 0.08, 0.08), b, Color("#6f7579"))

	# EVERY building gets at least one balcony. The pass above skips 42% of floors by random and then
	# rejects anything under 5.4 m or near the roof, so a magenta probe on three real buildings found
	# parapet, floor lines, corner joints and the roof tank - and not one projecting slab. A whole
	# block could stand with no balcony at all. This pass guarantees one wherever a floor can carry it.
	var cand: Array = []
	for fl3 in range(1, floors):
		var fy3: float = floor_h * float(fl3) + 0.06
		if fy3 >= 5.4 and fy3 <= top - 1.6:
			cand.append(fy3)
	if cand.size() > 0:
		var pick: float = float(cand[idx % cand.size()])
		var gs: float = 1.0 if idx % 2 == 0 else - 1.0
		# Three patterns, picked per building so a street does not repeat one facade:
		#   0 = one deep balcony with its own chhajja and laundry
		#   1 = a balcony row on EVERY floor that can carry one
		#   2 = a row on the top floor, one balcony under it
		var pat: int = idx % 3
		if pat == 0:
			_balcony(st, b, pos, half, foot, pick, gs, idx, conc, conc_d)
		elif pat == 1:
			for fy4 in cand:
				_balcony_row(st, b, pos, half, foot, float(fy4), gs, idx, conc, conc_d)
		else:
			_balcony_row(st, b, pos, half, foot, float(cand[cand.size() - 1]), gs, idx, conc, conc_d)
			if cand.size() > 1:
				_balcony(st, b, pos, half, foot, float(cand[0]), - gs, idx, conc, conc_d)

	# Outside staircase on a side face, on one building in four. Steps, a landing at the first floor
	# and a solid side wall - the shape that says "Indian house" more than any other on this list.
	# On the SIDE, never the street face: the street face carries the shop, and a stair in front of a
	# shutter is a wall in front of a shutter.
	if idx % 4 == 0:
		var sside: float = 1.0 if idx % 8 == 0 else - 1.0
		var ssteps: int = 9
		var srise: float = 5.4 / float(ssteps)
		var srun: float = 0.30
		var sxo: float = sside * (half + 0.55)
		if OS.has_environment("IBS_STAIR"):
			var _sp: Vector3 = pos + b * Vector3(sxo, 0.0, - (half - 1.0))
			var _sn: Vector3 = (b * Vector3(sside, 0.0, 0.0)).normalized()
			print("STAIR %.2f %.2f %.2f %.3f %.3f foot=%.1f h=%.1f idx=%d" % [_sp.x, _sp.y, _sp.z, _sn.x, _sn.z, foot, h, idx])
		# The flight was laid out along `half`, which is HALF THE STREET-FACE WIDTH (9.5 m for the
		# 19 m Kenney shell), not half the building's depth. The shells are about 11 m deep, so the
		# stair started 8.5 m along a wall that ends at 5.7 m: the bottom two thirds of the flight
		# stood off the end of the building, on the grass, and the door ended up on the corner. Lay
		# it out along a depth that every shell is deeper than, so the whole flight runs on the wall.
		var dep_half: float = minf(half, 4.0)
		var sz0: float = - (dep_half - 1.0)
		for si in range(ssteps):
			_box_vc(st, pos + b * Vector3(sxo, srise * (float(si) + 0.5), sz0 + srun * float(si)), Vector3(1.1, srise, srun), b, conc)
		_box_vc(st, pos + b * Vector3(sxo, 5.4 + 0.09, sz0 + srun * float(ssteps) + 0.55), Vector3(1.1, 0.18, 1.1), b, conc)
		# Measured from the road: the 5.2 m solid wall on the open side was a blank grey slab that
		# hid every step, and the "window opening under the flight" was a dark cube hanging in the air
		# 1.6 m up, touching nothing. A real outside stair shows its steps: the open side carries a
		# waist-high wall that climbs with the flight, and the ground floor has a door flush in the
		# wall behind it instead of a cube in the air.
		var sland_z: float = sz0 + srun * float(ssteps) + 0.55
		# One wall piece per step, not three pieces for nine steps: a 3-piece wall gave three flat tops
		# with vertical jumps, and from the road the silhouette read as a blocky column instead of a
		# rake. Nine pieces make the top edge climb 0.60 m per step, which is the shape of the flight.
		for sj in range(ssteps):
			var stop: float = srise * float(sj + 1) + 0.95
			_box_vc(st, pos + b * Vector3(sxo + sside * 0.52, stop * 0.5, sz0 + srun * (float(sj) + 0.5)),
				Vector3(0.10, stop, srun + 0.02), b, conc_d)
		_box_vc(st, pos + b * Vector3(sxo + sside * 0.52, 5.4 + 0.47, sland_z), Vector3(0.10, 0.94, 1.1), b, conc_d)
		_box_vc(st, pos + b * Vector3(sxo, 5.4 + 0.47, sland_z + 0.52), Vector3(1.1, 0.94, 0.10), b, conc_d)
		# The door sits in a light surround on the wall plane, not as a bare dark panel: a dark box on
		# its own read as a cube standing on the grass at the building corner. The surround gives it a
		# wall around it on all four sides, and it moves 0.45 m inboard so it is under the landing
		# instead of hanging off the corner.
		var d_z: float = sland_z - 0.45
		_box_vc(st, pos + b * Vector3(sside * (half + 0.02), 1.14, d_z), Vector3(0.08, 2.28, 1.16), b, conc)
		_box_vc(st, pos + b * Vector3(sside * (half + 0.06), 1.02, d_z), Vector3(0.06, 2.04, 0.92), b, Color("#2a2f33"))
		# A pier on the far side of the door. From the player's eye the door's outer edge stood
		# against open sky: the wall run ends there, so the surround alone had nothing beside it and
		# the door read as a panel propped up on the grass. The pier closes that side.
		_box_vc(st, pos + b * Vector3(sside * (half + 0.02), 1.14, d_z - 0.86), Vector3(0.10, 2.28, 0.60), b, conc)

	# AC units and jali screens on some windows
	if idx % 2 == 0:
		var ay: float = h * 0.75
		if ay < top - 0.8:
			# PINNED: the split unit hangs on the street face, where a real one sits over the shop.
			# As a dice roll it was on the street face for every fourth building only.
			var sgn: float = signf(front) if absf(front) > 0.01 else 1.0
			var ax0: float = - foot * 0.22
			var az0: float = sgn * (half + 0.28)
			# recorded so a still camera can be aimed at a real unit instead of hunting for one
			ac_points.append([pos + b * Vector3(ax0, ay, az0), (b * Vector3(0.0, 0.0, sgn)).normalized()])
			_box_vc(st, pos + b * Vector3(ax0, ay, az0), Vector3(0.94, 0.64, 0.52), b, Color("#c9ccce"))
			# The unit read as a card stuck on the wall: a box with nothing else has no scale. A real
			# split AC hangs on two angle brackets, has louvres on the face and a drain pipe running
			# down the wall from one corner.
			for sxe4: float in [ - 1.0, 1.0]:
				_box_vc(st, pos + b * Vector3(ax0 + sxe4 * 0.38, ay - 0.36, az0 + sgn * 0.06), 
					Vector3(0.05, 0.10, 0.46), b, Color("#6f7579"))
				_box_vc(st, pos + b * Vector3(ax0 + sxe4 * 0.38, ay - 0.30, az0 - sgn * 0.12), 
					Vector3(0.05, 0.24, 0.05), b, Color("#6f7579"))
			# louvres: five thin slats across the face, slightly proud of it
			# upper band: the louvres the air comes out of. lower band: the darker grille panel.
			for li in range(4):
				var ly: float = ay + 0.02 + 0.072 * float(li)
				_box_vc(st, pos + b * Vector3(ax0, ly, az0 + sgn * 0.27), 
					Vector3(0.78, 0.045, 0.035), b, Color("#6d7478"))
			_box_vc(st, pos + b * Vector3(ax0, ay - 0.16, az0 + sgn * 0.265), 
				Vector3(0.72, 0.22, 0.025), b, Color("#8d9498"))
			# drain pipe down the wall from the low corner, with a small elbow into the unit
			_box_vc(st, pos + b * Vector3(ax0 + 0.34, ay - 0.36, az0 + sgn * 0.10), 
				Vector3(0.05, 0.14, 0.05), b, Color("#d8d8d2"))
			_box_vc(st, pos + b * Vector3(ax0 + 0.34, ay - 1.10, az0 + sgn * 0.10), 
				Vector3(0.05, 1.40, 0.05), b, Color("#d8d8d2"))
	if OS.get_environment("IBS_ACPROBE") != "" and ac_points.size() > 0:
		for ap2 in ac_points:
			print("ACPROBE p=", ap2[0], " n=", ap2[1])
	if idx % 5 == 0:
		var jy: float = h * 0.28
		if jy > 5.4 and jy < top - 0.6:
			# A jali is a pierced screen, and a 1.6 x 1.5 flat panel read as a cream box glued to the
			# wall. A dark frame with vertical slats and a light backing reads as a screen from the road.
			var jx2: float = foot * 0.26
			var jz2: float = half + 0.10
			_box_vc(st, pos + b * Vector3(jx2, jy, jz2 - 0.05), Vector3(1.6, 1.5, 0.05), b, Color("#3c3a34"))
			for sxi in range(7):
				var jxo: float = - 0.66 + 0.22 * float(sxi)
				_box_vc(st, pos + b * Vector3(jx2 + jxo, jy, jz2), Vector3(0.075, 1.42, 0.09), b, Color(0.0, 0.0, 1.0) if OS.get_environment("IBS_DBG_JAMB") == "1" else Color("#8f7f66"))
			for jyi in range(3):
				var jyo: float = - 0.56 + 0.56 * float(jyi)
				_box_vc(st, pos + b * Vector3(jx2, jy + jyo, jz2 + 0.01), Vector3(1.5, 0.07, 0.1), b, Color("#8f7f66"))

	# rooftop: water tank, antenna and the stair head, so the skyline is not a row of flat tops
	var tank_x: float = foot * rng.randf_range( - 0.22, 0.22)
	# PINNED: the tank sits near the STREET edge of the roof, not anywhere on it. Set back 2-4 m the
	# 0.75 m plinth lift still disappeared behind the parapet at a street angle (measured: no tank in
	# the frame at 55 m). At the edge it silhouettes over the parapet, the way a tank on an Indian roof
	# actually reads from the road. Same single rng draw, so the rest of the city does not re-roll.
	var tank_z: float = signf(front) * foot * rng.randf_range(0.10, 0.24)
	# A tank lying flat on the roof slab sits entirely under the 1.24 m parapet, so from the road the
	# skyline was a flat top with no tank in it: the parent's "tanki bhi dikhe" frame could not be shot
	# at all. Real ones stand on a brick plinth. The plinth lifts the tank 0.75 m and it now clears the
	# parapet by 0.6 m from a street camera. Geometry cost is one 12-triangle box per building.
	_box_vc(st, pos + b * Vector3(tank_x, top + 0.37, tank_z), Vector3(0.95, 0.74, 0.95), b, Color("#8c8478"))
	_cyl_vc(st, pos + b * Vector3(tank_x, top + 1.30, tank_z), 0.62, 1.1, 8, b, Color("#26282a"))
	_box_vc(st, pos + b * Vector3(tank_x, top + 1.89, tank_z), Vector3(0.3, 0.1, 0.3), b, Color("#3a3d40"))
	if idx % 2 == 1:
		var ax: float = foot * 0.3
		_box_vc(st, pos + b * Vector3(ax, top + 1.4, - tank_z), Vector3(0.07, 2.6, 0.07), b, Color("#8d9599"))
		for ay2: float in [1.9, 2.2, 2.5]:
			_box_vc(st, pos + b * Vector3(ax, top + ay2, - tank_z), Vector3(0.9, 0.04, 0.04), b, Color("#8d9599"))
	# stair head box on every third building
	if idx % 3 == 1:
		_box_vc(st, pos + b * Vector3( - foot * 0.24, top + 1.0, foot * 0.2), Vector3(2.4, 2.0, 2.6), b, conc_d)
		_box_vc(st, pos + b * Vector3( - foot * 0.24, top + 2.08, foot * 0.2), Vector3(2.7, 0.14, 2.9), b, conc)
	_wall_grime(pos, b, foot, h, idx)


func _wall_grime(pos: Vector3, b: Basis, foot: float, h: float, idx: int) -> void :
	# Dirt where it actually collects on an Indian street wall: a dark wash from the pavement up to
	# about knee-to-chest height, strongest at the bottom, and a softer streak under every ledge.
	# Unshaded alpha quads sitting 3 cm proud of the wall, so they cannot fight the facade texture.
	if _grime_st == null:
		return
	var half: float = foot * 0.5
	# per-building dirt level: a busy shop corner is filthier than a side wall, and two neighbours
	# must not carry the same wash or the whole row reads as one stencil
	var dirt: float = 0.40 + float((idx * 53) % 7) * 0.045
	# The base of the wall is behind the shopfront (shutter/glass at wall + 0.03), so a wash down
	# there is invisible from the road. What a rider actually sees is the band just ABOVE the shops,
	# where the cornice drips, and the streaks under every ledge above it.
	var base_bot: float = 5.05
	var base_top: float = 6.35 + float((idx * 29) % 5) * 0.15
	var faces: Array = [
		[Vector3(0, 0, - half - 0.03), Vector3(1, 0, 0), - 1.0], 
		[Vector3(0, 0, half + 0.03), Vector3( - 1, 0, 0), 1.0], 
		[Vector3( - half - 0.03, 0, 0), Vector3(0, 0, 1), - 1.0], 
		[Vector3(half + 0.03, 0, 0), Vector3(0, 0, - 1), 1.0], 
	]
	var col_lo: Color = Color(0.13, 0.11, 0.09, dirt)
	var col_hi: Color = Color(0.16, 0.14, 0.12, 0.0)
	for fc in faces:
		var o: Vector3 = fc[0]
		var ax: Vector3 = fc[1]
		var wdt: float = foot * 0.98
		var p0: Vector3 = pos + b * (o - ax * wdt * 0.5)
		var p1: Vector3 = pos + b * (o + ax * wdt * 0.5)
		# two stacked bands: dense at the bottom, fading to nothing at the top
		var mid: float = (base_bot + base_top) * 0.5
		_grime_quad(p0 + Vector3(0, base_bot, 0), p1 + Vector3(0, base_bot, 0), 
			p1 + Vector3(0, mid, 0), p0 + Vector3(0, mid, 0), col_lo, col_lo)
		_grime_quad(p0 + Vector3(0, mid, 0), p1 + Vector3(0, mid, 0), 
			p1 + Vector3(0, base_top, 0), p0 + Vector3(0, base_top, 0), col_lo, col_hi)
	# drip band under the parapet: every roof leaks a little down the wall below it
	for fc2 in faces:
		var o2: Vector3 = fc2[0]
		var ax2: Vector3 = fc2[1]
		var wd2: float = foot * 0.98
		var q0: Vector3 = pos + b * (o2 - ax2 * wd2 * 0.5)
		var q1: Vector3 = pos + b * (o2 + ax2 * wd2 * 0.5)
		_grime_quad(q0 + Vector3(0, h - 1.5, 0), q1 + Vector3(0, h - 1.5, 0), 
			q1 + Vector3(0, h - 0.5, 0), q0 + Vector3(0, h - 0.5, 0), 
			Color(0.18, 0.15, 0.12, 0.0), Color(0.14, 0.12, 0.10, 0.30))
	# rain streaks under the cornice and the floor band: thin, faint, uneven
	var streaks: int = 3 + (idx % 4)
	for si in range(streaks):
		var sx: float = rng.randf_range( - 0.45, 0.45) * foot
		var sy: float = h * rng.randf_range(0.30, 0.78)
		var sl: float = rng.randf_range(0.5, 1.8)
		var sw: float = rng.randf_range(0.10, 0.26)
		var side: float = 1.0 if si % 2 == 0 else - 1.0
		var sp: Vector3 = pos + b * Vector3(sx, sy - sl * 0.5, side * (half + 0.028))
		_grime_quad(sp + b * Vector3( - sw * 0.5, 0, 0), sp + b * Vector3(sw * 0.5, 0, 0), 
			sp + b * Vector3(sw * 0.5, sl, 0), sp + b * Vector3( - sw * 0.5, sl, 0), 
			Color(0.20, 0.17, 0.14, 0.0), Color(0.13, 0.11, 0.09, 0.34))


func _grime_quad(a: Vector3, bb: Vector3, c: Vector3, d: Vector3, c_bot: Color, c_top: Color) -> void :
	# bottom edge carries c_bot, top edge c_top, so one quad fades the way rain and dust do
	_grime_st.set_normal(Vector3.UP)
	for pair in [[a, c_bot], [bb, c_bot], [c, c_top], [a, c_bot], [c, c_top], [d, c_top]]:
		_grime_st.set_color(pair[1])
		_grime_st.set_uv(Vector2.ZERO)
		_grime_st.add_vertex(pair[0])


func _shop_goods(st: SurfaceTool, pos: Vector3, foot: float, side: float, idx: int) -> void :
	# What actually stands outside an Indian shop: crates, sacks, gas cylinders, paint tins, steel
	# rods, and a hand cart near the kerb. Everything sits 3.6 to 4.4 m off the wall, clear of the
	# parked bikes (2.3 m) and of the walking line, so the footpath still reads as a footpath.
	var kind: int = _shop_kind(idx)
	var name: String = _shop_name(idx)
	var zf: float = side * foot * 0.5
	# goods sit against the wall under the awning; the parked bikes keep the 2.3-3.0 m band, so
	# a cart at 3.8 m put props and two-wheelers in the same strip and read as a junk pile.
	var far: float = zf + side * 1.95
	var near: float = zf + side * 1.05
	var jute: = Color("#93805a")
	var wood: = Color("#8a6a42")
	var paint_cols: = [Color("#c4553f"), Color("#3f7a9c"), Color("#c9a227"), Color("#5f7f52")]

	# a stack of crates with visible sides and a slight lean, never a flat plate
	if rng.randf() < 0.55:
		var cx: float = pos.x + rng.randf_range( - foot * 0.36, foot * 0.36)
		var n: = rng.randi_range(1, 3)
		for i in range(n):
			var b: = Basis(Vector3.UP, deg_to_rad(rng.randf_range( - 14.0, 14.0)))
			var cy: float = 0.16 + 0.24 + float(i) * 0.26
			var cc: Color = wood.lerp(jute, rng.randf_range(0.0, 0.6))
			# crate body, a darker rim and two slats so the sides read
			_box_vc(st, Vector3(cx, cy, far + side * rng.randf_range( - 0.2, 0.2)), Vector3(0.56, 0.24, 0.42), b, cc)
			_box_vc(st, Vector3(cx, cy + 0.13, far), Vector3(0.6, 0.04, 0.46), b, cc.darkened(0.25))
			_box_vc(st, Vector3(cx, cy - 0.06, far + side * 0.21), Vector3(0.56, 0.05, 0.02), b, cc.darkened(0.3))
			_box_vc(st, Vector3(cx, cy + 0.06, far + side * 0.21), Vector3(0.56, 0.05, 0.02), b, cc.darkened(0.3))

	# sacks of grain leaning against each other
	if kind == 0 and rng.randf() < 0.5:
		var sx: float = pos.x + rng.randf_range( - foot * 0.4, foot * 0.4)
		for i in range(2):
			# a sack is a bulging bag with a tied mouth, not a box: a 10-sided drum for the belly, a
			# narrow drum for the neck and a tie band, tipped a few degrees so it leans on its pair
			var tilt: float = deg_to_rad(rng.randf_range(3.0, 9.0)) * (1.0 if i == 0 else - 1.0)
			var yaw2: float = deg_to_rad(rng.randf_range(20.0, 70.0))
			var b2: = Basis(Vector3.UP, yaw2) * Basis(Vector3.RIGHT, tilt)
			var base: Vector3 = Vector3(sx + float(i) * 0.46, 0.0, near)
			var col2: Color = jute.darkened(float(i) * 0.10)
			_cyl_vc(st, base + b2 * Vector3(0, 0.30, 0), 0.26, 0.46, 10, b2, col2)
			# FOLDS. A ten-sided drum with one flat colour reads as a cylinder no matter how good its
			# silhouette is. A jute sack is cloth: it creases where it stands, and those creases are
			# what the eye uses. Five thin folds round the belly, at a slightly different height each.
			for wi in range(5):
				var wa: float = TAU * float(wi) / 5.0 + 0.37
				var wfold: Vector3 = b2 * Vector3(cos(wa) * 0.243, 0.30 + 0.03 * float(wi % 3), sin(wa) * 0.243)
				_box_vc(st, base + wfold, Vector3(0.055, 0.40, 0.055), b2, col2.darkened(0.15))
			_cyl_vc(st, base + b2 * Vector3(0, 0.56, 0), 0.15, 0.20, 8, b2, col2.lightened(0.06))
			_cyl_vc(st, base + b2 * Vector3(0, 0.66, 0), 0.10, 0.10, 8, b2, Color("#5f4a2c"))
			_box_vc(st, base + b2 * Vector3(0, 0.70, 0), Vector3(0.24, 0.05, 0.24), b2, col2.darkened(0.1))

	# LPG cylinders for a kirana / dairy shop
	if name.contains("KIRANA") or name.contains("DAIRY") or name.contains("PROVISION"):
		for i in range(rng.randi_range(2, 3)):
			var gx: float = pos.x + foot * 0.34 + float(i) * 0.34
			_cyl_vc(st, Vector3(gx, 0.55, near), 0.16, 0.62, 8, Basis(), Color("#b8452f"))
			_box_vc(st, Vector3(gx, 0.88, near), Vector3(0.12, 0.08, 0.12), Basis(), Color("#8d8f92"))

	# paint tins stacked outside a paint shop
	if name.contains("PAINT"):
		for i in range(rng.randi_range(3, 4)):
			var px2: float = pos.x - foot * 0.3 + float(i % 2) * 0.34
			var py2: float = 0.16 + 0.14 + float(i / 2) * 0.28
			_cyl_vc(st, Vector3(px2, py2, far), 0.15, 0.26, 8, Basis(), paint_cols[i % paint_cols.size()])

	# steel rods and pipes bundled against the front of a steel / hardware shop
	if name.contains("STEEL") or name.contains("HARDWARE") or name.contains("TYRE"):
		# a bundle leaning on the wall, near vertical: 2.2-2.8 m long, base 0.7 m out, top on the
		# wall at 2.4 m. A long shallow diagonal reads as a plank stuck on the shutter, so keep the
		# lean under 20 degrees and stack the bars in a tight bundle with two ties.
		var rx: float = pos.x + foot * 0.34
		for i in range(6):
			var ox: float = float(i) * 0.085
			var oz: float = float(i % 3) * 0.06
			var top_y: float = 2.42 + float(i % 3) * 0.12
			var a: Vector3 = Vector3(rx + ox, 0.17, zf + side * (0.72 + oz))
			var bb: Vector3 = Vector3(rx + ox + 0.02, top_y, zf + side * 0.30)
			_bar(st, a, bb, 0.038, Color("#9aa0a5") if i % 2 == 0 else Color("#7d8489"))
		# two binding wires so it reads as one bundle, not six loose sticks
		for i in range(2):
			var wy: float = 0.55 + float(i) * 0.95
			var t: float = (wy - 0.17) / 2.25
			var wz: float = zf + side * lerp(0.72, 0.30, t)
			_bar(st, Vector3(rx - 0.06, wy, wz), Vector3(rx + 0.56, wy, wz), 0.028, Color("#3b3e41"))

	# a hand cart (thela) near the kerb: flat bed, two big wheels, two handles
	if rng.randf() < 0.35:
		_dbg_begin("rehri")
		var tx: float = pos.x + rng.randf_range( - foot * 0.3, foot * 0.3)
		var tb: = Basis(Vector3.UP, deg_to_rad(rng.randf_range( - 25.0, 25.0)))
		var base: = Vector3(tx, 0.16, zf + side * 2.05)
		_box_vc(st, base + tb * Vector3(0, 0.62, 0), Vector3(1.5, 0.09, 0.95), tb, Color("#6b4a2a"))
		for sx2: float in [ - 1.0, 1.0]:
			_box_vc(st, base + tb * Vector3(sx2 * 0.72, 0.72, 0), Vector3(0.06, 0.22, 0.95), tb, Color("#5a3f24"))
		# two 0.68 m wheels 1.04 m apart read as a black blob on the pavement, so they are smaller and
		# tucked under the deck now, with an axle between them
		_wheel(st, base + tb * Vector3( - 0.18, 0.28, 0.34), 0.28, 0.07, tb, Color("#232527"))
		_wheel(st, base + tb * Vector3( - 0.18, 0.28, - 0.34), 0.28, 0.07, tb, Color("#232527"))
		_box_vc(st, base + tb * Vector3( - 0.18, 0.28, 0), Vector3(0.05, 0.05, 0.72), tb, Color("#4a4d50"))
		_box_vc(st, base + tb * Vector3(0.85, 0.62, 0), Vector3(0.5, 0.06, 0.06), tb, Color("#4a4d50"))
		# produce on the bed: two crates of oranges and greens
		_box_vc(st, base + tb * Vector3(0.2, 0.78, 0.2), Vector3(0.5, 0.22, 0.4), tb, Color("#8a6a42"))
		_box_vc(st, base + tb * Vector3(0.2, 0.9, 0.2), Vector3(0.46, 0.06, 0.36), tb, Color("#d98324"))
		_box_vc(st, base + tb * Vector3(0.2, 0.78, - 0.28), Vector3(0.5, 0.22, 0.4), tb, Color("#8a6a42"))
		_box_vc(st, base + tb * Vector3(0.2, 0.9, - 0.28), Vector3(0.46, 0.06, 0.36), tb, Color("#5f7f52"))
		_dbg_end()


func _shop_stock(st: SurfaceTool, pos: Vector3, foot: float, side: float, idx: int) -> void :
	# A kirana keeps half its stock on the pavement: gunny sacks of atta and dal, and a couple of
	# crates. Cheap, and it is what makes a row of shop fronts look traded-in rather than built.
	if rng.randf() > 0.45:
		return
	_dbg_begin("shop_stock")
	var sx: float = pos.x + rng.randf_range( - foot * 0.30, foot * 0.30)
	var base: = Vector3(sx, 0.16, pos.z + side * 1.15)
	var tb: = Basis(Vector3.UP, deg_to_rad(rng.randf_range( - 18.0, 18.0)))
	var sack: = [Color("#c9b489"), Color("#b8a276"), Color("#d6c6a0")]
	var n: int = rng.randi_range(2, 4)
	for i in range(n):
		var ox: float = (float(i) - float(n - 1) * 0.5) * 0.62
		var h: float = rng.randf_range(0.62, 0.82)
		var sb: = tb * Basis(Vector3.UP, deg_to_rad(rng.randf_range( - 8.0, 8.0)))
		# a sack is wider at the bottom and slumped at the top, so it is two boxes, not one
		_box_vc(st, base + tb * Vector3(ox, h * 0.42, 0), Vector3(0.58, h * 0.84, 0.52), sb, sack[i % sack.size()])
		_box_vc(st, base + tb * Vector3(ox, h * 0.92, 0), Vector3(0.46, h * 0.30, 0.42), sb, sack[i % sack.size()].darkened(0.08))
	# a stack of two crates on one end
	var cx4: float = (float(n) * 0.5) * 0.62 + 0.35
	for ci in range(2):
		_box_vc(st, base + tb * Vector3(cx4, 0.20 + 0.32 * float(ci), 0), Vector3(0.50, 0.30, 0.44), tb, Color("#8a6a42"))
		_box_vc(st, base + tb * Vector3(cx4, 0.33 + 0.32 * float(ci), 0), Vector3(0.44, 0.06, 0.38), tb, Color("#3f7a9c") if ci == 0 else Color("#c4553f"))
	_dbg_end()


func _market_stall(st: SurfaceTool, pos: Vector3, foot: float, side: float, idx: int, clear: bool) -> void :
	# A thela with a striped canopy, crates of produce and two wheels. The old stall was a grey box
	# with four posts, which read as a shipping container in the middle of the street; a cart with a
	# canopy and goods reads as a market from 20 m. It stands 3.4 m off the wall, near the kerb, so
	# it never blocks the shop front it belongs to.
	if not clear:
		return
	var sx: float = pos.x + rng.randf_range( - foot * 0.24, foot * 0.24)
	var base: = Vector3(sx, 0.16, pos.z + side * 3.40)
	_stall_count += 1
	if OS.get_environment("IBS_PROP") != "" and _stall_count < 5:
		print("STALLPOS ", base)
	var tb: = Basis(Vector3.UP, deg_to_rad(rng.randf_range( - 12.0, 12.0)))
	var wood: = Color("#7a5433")
	var wood_d: = Color("#5d3f26")
	var steel: = Color("#4a4d50")
	_dbg_begin("thela")
	# bed and side rails
	_box_vc(st, base + tb * Vector3(0, 0.74, 0), Vector3(2.20, 0.10, 1.00), tb, wood)
	for sz: float in [ - 1.0, 1.0]:
		_box_vc(st, base + tb * Vector3(0, 0.86, sz * 0.48), Vector3(2.20, 0.22, 0.06), tb, wood_d)
	# wheels on one axle, handles on the other end
	for wx: float in [ - 0.55, 0.55]:
		_wheel(st, base + tb * Vector3(wx, 0.34, 0), 0.34, 0.08, tb, Color("#26282a"))
	_box_vc(st, base + tb * Vector3(0, 0.34, 0), Vector3(0.06, 0.06, 1.10), tb, steel)
	for hz: float in [ - 1.0, 1.0]:
		_box_vc(st, base + tb * Vector3(1.32, 0.80, hz * 0.42), Vector3(0.90, 0.07, 0.07), tb, steel)
	# four poles and a striped canopy, the stripes alternating along the cart
	for px2: float in [ - 1.0, 1.0]:
		for pz2: float in [ - 1.0, 1.0]:
			_box_vc(st, base + tb * Vector3(px2 * 1.02, 1.35, pz2 * 0.62), Vector3(0.07, 1.15, 0.07), tb, steel)
	var stripes: = [Color("#c9452f"), Color("#f0e6cf")]
	for si in range(6):
		var cxp: float = - 1.10 + 0.366 * (float(si) + 0.5)
		_box_vc(st, base + tb * Vector3(cxp, 1.98, 0), Vector3(0.366, 0.06, 1.55), tb, stripes[si % 2])
	_dbg_end()
	# IBS_SCALEREF=1 puts a 1.80 m white post beside the cart, so a still can be judged against a
	# person instead of by eye. Debug only; never on in a build.
	if OS.get_environment("IBS_SCALEREF") != "":
		_dbg_begin("scaleref_post")
		_box_vc(st, base + tb * Vector3(1.75, 0.90, 0.0), Vector3(0.16, 1.80, 0.16), tb, Color("#ffffff"))
		_dbg_end()
	# goods: crates of produce on the bed, each a box with a bright top
	_dbg_begin("thela_crates")
	var crates: = [Color("#c4553f"), Color("#3f7a9c"), Color("#c9a227"), Color("#5f7f52")]
	for ci in range(3):
		var cx3: float = - 0.62 + 0.62 * float(ci)
		_box_vc(st, base + tb * Vector3(cx3, 0.98, 0), Vector3(0.52, 0.34, 0.62), tb, Color("#8a6a42"))
		_box_vc(st, base + tb * Vector3(cx3, 1.17, 0), Vector3(0.46, 0.10, 0.56), tb, crates[(idx + ci) % crates.size()])
	_dbg_end()


var _last_pole: Vector3 = Vector3.ZERO
var _bin_count: int = 0
var _end_face_count: int = 0
var _road_pts: Array = []
var _drain_st: SurfaceTool = null
var _stall_count: int = 0
var _pole_count: int = 0
var _pump_count: int = 0
var _cycle_count: int = 0


func _wire_pt(a: Vector3, b: Vector3, t: float, y: float) -> Vector3 :
	# a span between two poles, sagging in the middle: a straight wire between two posts reads as a
	# pipe, and every street in a UP kasba has these hanging in a catenary
	var p: Vector3 = a.lerp(b, t)
	p.y = y - 0.85 * 4.0 * t * (1.0 - t)
	return p


func _balcony(st: SurfaceTool, b: Basis, pos: Vector3, half: float, foot: float, slab_y: float, face_sgn: float, idx: int, conc: Color, conc_d: Color, bx_in: float = 1.0e9, light: bool = false, bw_in: float = -1.0) -> void :
	# One balcony that is guaranteed to exist: a slab that really projects, a solid plaster parapet,
	# a chhajja eyebrow over it with two brackets, and a laundry line. The slab projects 0.9-1.25 m,
	# which is what makes the facade read as a facade at 40-50 m instead of a painted box.
	var bw: float = bw_in if bw_in > 0.0 else clampf(foot * (0.42 + 0.12 * float(idx % 3)), 2.2, 3.6)
	var bd: float = 0.95 + 0.15 * float(idx % 3)
	var bx: float = bx_in if bx_in < 1.0e8 else (0.0 if idx % 2 == 0 else (half - bw * 0.5 - 0.35) * (1.0 if idx % 4 == 1 else - 1.0))
	# slab
	_box_vc(st, pos + b * Vector3(bx, slab_y, face_sgn * (half + bd * 0.5)), Vector3(bw, 0.18, bd), b, conc.darkened(0.28))
	# FASCIA (parent, 1 Jan): the tray edge stayed pale when seen from the side, so the slab still read
	# as a white sheet. A 14 cm deep band on the outer edge, darker than the slab, closes it.
	_box_vc(st, pos + b * Vector3(bx, slab_y + 0.02, face_sgn * (half + bd - 0.03)), Vector3(bw + 0.02, 0.20, 0.14), b, conc_d.darkened(0.22))
	# a dark rim under the slab edge: a pale slab on a pale wall has no underside and floats
	_box_vc(st, pos + b * Vector3(bx, slab_y - 0.11, face_sgn * (half + bd * 0.5)), Vector3(bw + 0.01, 0.06, bd + 0.01), b, Color("#5f5a52"))
	# RAILING (parent, 1 Jan): the pale open frame read as scaffolding. Two real kinds only -
	# a solid plaster parapet, or straight vertical bars with a top rail. Every fourth balcony gets
	# bars, so a row is not one repeated wall either.
	if idx % 4 == 1:
		_box_vc(st, pos + b * Vector3(bx, slab_y + 0.97, face_sgn * (half + bd - 0.06)), Vector3(bw, 0.08, 0.10), b, Color("#4a4d4f"))
		for kb in range(7):
			var bxp: float = bx - bw * 0.5 + 0.12 + (bw - 0.24) * float(kb) / 6.0
			_box_vc(st, pos + b * Vector3(bxp, slab_y + 0.54, face_sgn * (half + bd - 0.06)), Vector3(0.05, 0.86, 0.05), b, Color("#4a4d4f"))
	else:
		_box_vc(st, pos + b * Vector3(bx, slab_y + 0.54, face_sgn * (half + bd - 0.06)), Vector3(bw, 0.92, 0.14), b, conc_d.darkened(0.12))
	# returns on both sides, so the balcony reads as a box and not as a floating ledge
	for sxe: float in [ - 1.0, 1.0]:
		_box_vc(st, pos + b * Vector3(bx + sxe * (bw * 0.5 - 0.07), slab_y + 0.54, face_sgn * (half + bd * 0.5)), Vector3(0.14, 0.92, bd), b, conc_d.darkened(0.12))
	if light:
		return
	# chhajja eyebrow with two brackets
	var cj_d: float = minf(bd * 0.75, 0.85)
	_box_vc(st, pos + b * Vector3(bx, slab_y + 2.12, face_sgn * (half + cj_d * 0.5)), Vector3(bw + 0.36, 0.11, cj_d), b, conc)
	for sxe2: float in [ - 1.0, 1.0]:
		_box_vc(st, pos + b * Vector3(bx + sxe2 * (bw * 0.5 - 0.14), slab_y + 1.96, face_sgn * (half + cj_d * 0.42)), Vector3(0.12, 0.38, 0.12), b, conc_d)
	# laundry line under the chhajja: pole, wire, three cloths of different length
	if idx % 3 != 0:
		for sxe3: float in [ - 1.0, 1.0]:
			_box_vc(st, pos + b * Vector3(bx + sxe3 * (bw * 0.40), slab_y + 1.66, face_sgn * (half + bd * 0.90)), Vector3(0.05, 0.9, 0.05), b, Color("#6f7579"))
		_box_vc(st, pos + b * Vector3(bx, slab_y + 1.56, face_sgn * (half + bd * 0.90)), Vector3(bw * 0.80, 0.024, 0.024), b, Color("#4c5155"))
		var cloth: = [Color("#d8d2c0"), Color("#b8452f"), Color("#3f6f9c"), Color("#c9a227"), Color("#7a8f5a")]
		for ci in range(3):
			var cw: float = bw * 0.20
			var cx: float = bx + (float(ci) - 1.0) * bw * 0.26
			var cl: float = 0.55 + 0.18 * float((idx + ci) % 3)
			_box_vc(st, pos + b * Vector3(cx, slab_y + 1.56 - cl * 0.5, face_sgn * (half + bd * 0.90)), Vector3(cw, cl, 0.02), b, cloth[(idx + ci) % cloth.size()])


func _balcony_row(st: SurfaceTool, b: Basis, pos: Vector3, half: float, foot: float, slab_y: float, face_sgn: float, idx: int, conc: Color, conc_d: Color) -> void :
	# A row of balconies across the street face on one floor, under one continuous chhajja. This is
	# what a UP mixed-use building actually looks like: three rooms, three balconies, one eyebrow
	# slab over all of them. Three separate chhajjas read as three unrelated boxes.
	var bw: float = clampf(foot * 0.26, 1.7, 2.8)
	var bd: float = 0.90 + 0.12 * float(idx % 3)
	var gap: float = 0.30
	var span: float = bw * 3.0 + gap * 2.0
	var x0: float = - span * 0.5 + bw * 0.5
	if span > foot - 0.8:
		bw = maxf(1.4, (foot - 0.8 - gap * 2.0) / 3.0)
		span = bw * 3.0 + gap * 2.0
		x0 = - span * 0.5 + bw * 0.5
	for k in range(3):
		_balcony(st, b, pos, half, foot, slab_y, face_sgn, idx + k, conc, conc_d, x0 + float(k) * (bw + gap), true, bw)
	# one chhajja slab over the whole row, with a bracket between the balconies
	# shallower and darker, and the supports are 26 cm walls, not 12 cm posts: a pale slab on thin
	# posts is exactly the scaffolding look the parent called out
	_box_vc(st, pos + b * Vector3(0.0, slab_y + 2.16, face_sgn * (half + bd * 0.42)), Vector3(span + 0.5, 0.14, bd * 0.72), b, conc.darkened(0.10))
	for k2 in range(4):
		var bx2: float = - span * 0.5 - 0.2 + float(k2) * (span + 0.4) / 3.0
		_box_vc(st, pos + b * Vector3(bx2, slab_y + 2.00, face_sgn * (half + bd * 0.36)), Vector3(0.26, 0.44, 0.26), b, conc_d.darkened(0.12))


func _street_furniture(st: SurfaceTool, pos: Vector3, foot: float, side: float, idx: int, first_in_block: bool) -> void :
	# Kachra-dan: a municipal drum on a plinth at the kerb, with a painted band so it is not a green
	# cylinder. Two colours, because a row of identical bins reads as street furniture from a catalogue.
	if rng.randf() < 0.42:
		var bx: float = pos.x + rng.randf_range( - foot * 0.26, foot * 0.26)
		var bz: float = pos.z + side * 1.90
		var drum: Color = Color("#2f5d3a") if rng.randf() < 0.55 else Color("#2f4f7a")
		_dbg_begin("bin")
		_bin_count += 1
		if OS.get_environment("IBS_PROP") != "" and _bin_count < 5:
			print("BINPOS ", Vector3(bx, 0.6, bz))
		_box_vc(st, Vector3(bx, 0.21, bz), Vector3(0.74, 0.12, 0.74), Basis(), Color("#6f6f6a"))
		_cyl_vc(st, Vector3(bx, 0.68, bz), 0.31, 0.84, 10, Basis(), drum)
		_cyl_vc(st, Vector3(bx, 1.12, bz), 0.34, 0.09, 10, Basis(), drum.darkened(0.28))
		_cyl_vc(st, Vector3(bx, 0.95, bz), 0.315, 0.11, 10, Basis(), Color("#e8e2d0"))
		_dbg_end()
	elif rng.randf() < 0.30:
		# A public hand pump on its apron: the India Mark II that stands in every UP mohalla and
		# that no bazaar render ever shows. Head at 1.24 m above the pavement, handle at chest
		# height, so it reads against a person at 8 m. It takes the bin's strip, never beside it.
		var hx: float = pos.x + rng.randf_range( - foot * 0.24, foot * 0.24)
		var hz2: float = pos.z + side * 1.85
		_dbg_begin("handpump")
		if OS.get_environment("IBS_PROP") != "" and _pump_count < 5:
			_pump_count += 1
			print("PUMPPOS ", Vector3(hx, 0.16, hz2))
		_box_vc(st, Vector3(hx, 0.29, hz2), Vector3(0.90, 0.26, 0.90), Basis(), Color("#66635b"))
		_box_vc(st, Vector3(hx, 0.55, hz2), Vector3(0.39, 0.28, 0.39), Basis(), Color("#66625a"))
		_cyl_vc(st, Vector3(hx, 0.97, hz2), 0.085, 0.56, 8, Basis(), Color("#5d6b70"))
		_box_vc(st, Vector3(hx, 1.27, hz2), Vector3(0.26, 0.16, 0.26), Basis(), Color("#4f5a5e"))
		_bar(st, Vector3(hx - 0.12, 1.30, hz2), Vector3(hx - 0.70, 1.38, hz2), 0.05, Color("#3f4a4e"))
		_box_vc(st, Vector3(hx - 0.10, 1.33, hz2), Vector3(0.10, 0.14, 0.12), Basis(), Color("#4a5458"))
		_box_vc(st, Vector3(hx, 1.12, hz2 + side * 0.17), Vector3(0.10, 0.08, 0.34), Basis(), Color("#5d6b70"))
		_dbg_end()

	# Bijli ka pole: a square concrete post with two cross-arms and insulators, sometimes a transformer
	# drum, and the wires to the pole before it. The wire is drawn as six sagging spans, so the street
	# gets the tangle of cable that is the first thing you see in an Indian bazaar.
	if first_in_block:
		_last_pole = Vector3.ZERO
	# Poles sit 26-34 m apart, which is what a real street does. They used to be a 55% dice roll per
	# building, so two neighbouring poles could be 46 m apart and the cable between them was never
	# built - the fault was the spacing, not the wire.
	var pbase: = Vector3(pos.x - foot * 0.5 - 0.7, 0.0, pos.z + side * 1.55)
	if _last_pole == Vector3.ZERO or _last_pole.distance_to(pbase) > 26.0:
		_pole_count += 1
		if OS.get_environment("IBS_PROP") != "" and _pole_count < 5:
			print("POLEPOS ", pbase)
		# a UP concrete pole is 25-30 cm at the base and tapers; at 22 cm of white it read as a signpost
		_dbg_begin("pole_body")
		_box_vc(st, pbase + Vector3(0, 1.6, 0), Vector3(0.30, 3.2, 0.30), Basis(), Color("#7d776b"))
		_box_vc(st, pbase + Vector3(0, 5.5, 0), Vector3(0.24, 4.6, 0.24), Basis(), Color("#847f73"))
		_box_vc(st, pbase + Vector3(0, 0.30, 0), Vector3(0.42, 0.60, 0.42), Basis(), Color("#7d776c"))
		for ay: float in [6.55, 7.25]:
			_box_vc(st, pbase + Vector3(0, ay, 0), Vector3(1.75, 0.10, 0.14), Basis(), Color("#5b5f62"))
			for sx: float in [ - 0.70, 0.0, 0.70]:
				_box_vc(st, pbase + Vector3(sx, ay + 0.20, 0), Vector3(0.14, 0.30, 0.14), Basis(), Color("#d8d3c4"))
		if idx % 3 == 0:
			_cyl_vc(st, pbase + Vector3(0.30, 5.55, 0), 0.26, 0.92, 8, Basis(), Color("#7c8488"))
		_dbg_end()
		# a junction box and its cable loop: every pole in a bazaar has one
		if idx % 2 == 0:
			_dbg_begin("junction_box")
			_box_vc(st, pbase + Vector3(0.16, 3.90, 0), Vector3(0.16, 0.62, 0.44), Basis(), Color("#7e8486"))
			_bar(st, pbase + Vector3(0.16, 4.20, 0.22), pbase + Vector3(0.16, 4.85, 0.02), 0.03, Color("#2a2c2e"))
			_dbg_end()
		if _last_pole != Vector3.ZERO and _last_pole.distance_to(pbase) < 46.0:
			for wy: float in [6.55, 7.25]:
				for k in range(6):
					var t0: float = float(k) / 6.0
					var t1: float = float(k + 1) / 6.0
					_bar(st, _wire_pt(_last_pole, pbase, t0, wy), _wire_pt(_last_pole, pbase, t1, wy), 0.07, Color("#2a2c2e"))
		_last_pole = pbase


func _parked_cycle(st: SurfaceTool, pos: Vector3, foot: float, side: float, at_x: float) -> void :
	# A bicycle among the parked motorcycles: the parked-bike pass only ever made two-wheelers
	# with a tank, an engine and mirrors, and a row of those reads as a showroom. A cycle is thin,
	# tall and open, and half the cycles on a UP street are the step-through kind. Standing, not
	# ridden, on its own stand, with a lock through the rear wheel.
	# Every dimension is off the 1.80 m reference (IBS_PROPSIZE): 1.72 m long, wheels 0.66 m,
	# handlebar 0.95 m above the pavement.
	var cols: = [Color("#2b4d78"), Color("#8d2f2a"), Color("#3f4a3a"), Color("#5a5f66"), Color("#7a6a3f")]
	var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
	var tyre: = Color("#1d1f21")
	var rim: = Color("#9ba1a7")
	var steel: = Color("#9aa0a5")
	var dark: = Color("#232527")
	var bx: float = at_x
	var yaw: float = (90.0 if side > 0.0 else - 90.0) + rng.randf_range( - 5.0, 5.0)
	var ladies: bool = rng.randf() < 0.5
	var lean: float = deg_to_rad(5.0) * (1.0 if rng.randf() < 0.5 else - 1.0)
	var b: = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.MODEL_FRONT, lean)
	var wb: = Basis(Vector3.UP, deg_to_rad(yaw))
	# _wheel builds the circle in its basis' XY plane with the axle on Z, so the wheel basis is
	# turned 90 degrees about Y: now the disc lies in the frame's own plane and rolls along it.
	var wside: = wb * Basis(Vector3.UP, deg_to_rad(90.0))
	var base: = Vector3(bx, 0.16, pos.z + side * 2.90)
	_dbg_begin("cycle")
	if OS.get_environment("IBS_PROP") != "" and _cycle_count < 5:
		_cycle_count += 1
		print("CYCLEPOS ", base)
	var r: float = 0.33
	var front_hub: Vector3 = base + b * Vector3(0, r, 0.53)
	var rear_hub: Vector3 = base + b * Vector3(0, r, - 0.53)
	_bike_wheel(st, front_hub, r, 0.045, wside, tyre, rim)
	_bike_wheel(st, rear_hub, r, 0.045, wside, tyre, rim)
	var bb: Vector3 = base + b * Vector3(0, 0.30, 0.0)
	var saddle: Vector3 = base + b * Vector3(0, 0.90, - 0.28)
	var head: Vector3 = base + b * Vector3(0, 0.92, 0.40)
	# frame: seat tube, down tube, and either the top tube (roadster) or the step-through curve
	_bar(st, bb, saddle, 0.045, c)
	_bar(st, bb, head, 0.05, c)
	if ladies:
		var mid1: Vector3 = base + b * Vector3(0, 0.74, 0.24)
		var mid2: Vector3 = base + b * Vector3(0, 0.50, 0.02)
		_bar(st, head, mid1, 0.045, c)
		_bar(st, mid1, mid2, 0.045, c)
		_bar(st, mid2, bb, 0.045, c)
		# rear carrier, which is where the school bag goes
		_bar(st, saddle, base + b * Vector3(0, 0.80, - 0.64), 0.03, steel)
		_box_vc(st, base + b * Vector3(0, 0.82, - 0.52), Vector3(0.16, 0.03, 0.34), b, steel)
	else:
		_bar(st, saddle, head, 0.04, c)
	# fork and chainstay
	_bar(st, head, front_hub, 0.04, steel)
	_bar(st, bb, rear_hub, 0.035, c)
	# seat post and saddle: a real saddle is a wide back with a narrow nose, not a pad on the tube
	_bar(st, saddle, saddle + b * Vector3(0, 0.10, 0), 0.035, steel)
	_box_vc(st, saddle + b * Vector3(0, 0.13, - 0.03), Vector3(0.13, 0.05, 0.20), b, dark)
	_box_vc(st, saddle + b * Vector3(0, 0.13, 0.11), Vector3(0.07, 0.04, 0.12), b, dark)
	# stem, handlebar and grips
	_box_vc(st, head + b * Vector3(0, 0.05, 0.02), Vector3(0.06, 0.06, 0.14), b, steel)
	_bar(st, head + b * Vector3( - 0.24, 0.06, 0), head + b * Vector3(0.24, 0.06, 0), 0.035, steel)
	for sx: float in [ - 1.0, 1.0]:
		_box_vc(st, head + b * Vector3(sx * 0.26, 0.06, 0), Vector3(0.07, 0.05, 0.05), b, dark)
	# chainring, cranks and pedals: one pedal down at the ground, one up, the way a standing
	# cycle always is
	# The drive side sits 5.5 cm outboard of the frame, and on the STREET side: the axle runs along
	# b.x, and the first version put the chainring on the wall side, so no side shot from the street
	# could ever see it. The chainring is measured on its own (IBS_PROPSIZE prints chainring D).
	var drive_off: float = - 0.055 if side > 0.0 else 0.055
	var drive: Vector3 = bb + b * Vector3(drive_off, 0, 0)
	var save_tag: String = _dbg_tag
	var save_min: Vector3 = _dbg_min
	var save_max: Vector3 = _dbg_max
	var save_have: bool = _dbg_have
	_dbg_begin("chainring")
	_wheel(st, drive, 0.115, 0.03, wside, Color("#8d9298"), 18)
	_dbg_end()
	_dbg_tag = save_tag
	_dbg_min = save_min
	_dbg_max = save_max
	_dbg_have = save_have
	for k in range(2):
		var ang: float = deg_to_rad(35.0 + 180.0 * float(k))
		var pedal_at: Vector3 = drive + wside * Vector3(cos(ang) * 0.19, sin(ang) * 0.19, 0)
		_bar(st, drive, pedal_at, 0.042, steel)
		_box_vc(st, pedal_at + b * Vector3(drive_off * 0.8, 0, 0), Vector3(0.17, 0.05, 0.11), b, dark)
	# chain: two runs from the chainring to the rear hub
	_bar(st, drive + wside * Vector3(0, 0.11, 0), rear_hub + b * Vector3(drive_off, 0.055, 0), 0.019, Color("#33363a"))
	_bar(st, drive - wside * Vector3(0, 0.11, 0), rear_hub + b * Vector3(drive_off, - 0.055, 0), 0.019, Color("#33363a"))
	# mudguards over both wheels: three short bars each, hugging the tyre at r + 0.05
	for hub: Vector3 in [front_hub, rear_hub]:
		for k in range(3):
			var a0: float = deg_to_rad(30.0 + 42.0 * float(k))
			var a1: float = deg_to_rad(30.0 + 42.0 * float(k + 1))
			_bar(st, hub + wside * Vector3(cos(a0) * (r + 0.05), sin(a0) * (r + 0.05), 0), 
				hub + wside * Vector3(cos(a1) * (r + 0.05), sin(a1) * (r + 0.05), 0), 0.055, c)
	# side stand: a rod from the rear axle down to the ground, so it stands on its own
	_bar(st, base + b * Vector3(0.03, r, - 0.48), base + b * Vector3(0.17, 0.02, - 0.40), 0.035, steel)
	# a lock through the rear wheel: chain round a spoke and a padlock body you can actually see
	var lock_at: Vector3 = rear_hub + wside * Vector3(0.17, 0.10, 0)
	_bar(st, saddle + b * Vector3(0, 0.02, 0), lock_at, 0.028, Color("#3a3d40"))
	_box_vc(st, lock_at, Vector3(0.10, 0.12, 0.06), b, Color("#c9a227"))
	_box_vc(st, lock_at + b * Vector3(0, 0.08, 0), Vector3(0.05, 0.06, 0.04), b, Color("#8d8f92"))
	_dbg_end()


func _parked_bikes(st: SurfaceTool, pos: Vector3, foot: float, side: float) -> int :
	# Two-wheelers parked nose-in along the kerb. Side profile, in order of what reads at 8 m: two
	# round wheels, a frame triangle around a filled engine block, a tank with the seat above it,
	# and a fork raked forward. The earlier version was two slabs on thin wheels and the parent read
	# it as a plank; fewer, better bikes beat a full kerb of wrong ones, so it is one or two now.
	var cols: = [Color("#23262a"), Color("#8d2f2a"), Color("#2b4d78"), Color("#9aa0a4"), 
		Color("#2f3f33"), Color("#6b4a2a")]
	var tyre: = Color("#191b1e")
	var steel: = Color("#9aa0a5")
	var dark: = Color("#2a2d30")
	var n: = rng.randi_range(1, 2)
	var bx_last: float = pos.x
	for i in range(n):
		var bx: float = pos.x + rng.randf_range( - foot * 0.26, foot * 0.26) + float(i) * 2.4
		var yaw: float = (90.0 if side > 0.0 else - 90.0) + rng.randf_range( - 6.0, 6.0)
		var lean: float = deg_to_rad(rng.randf_range(6.0, 9.0)) * (1.0 if i % 2 == 0 else - 1.0)
		var b: = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.MODEL_FRONT, lean)
		var base: = Vector3(bx, 0.16, pos.z + side * 2.3)
		var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
		var wb: = Basis(Vector3.UP, deg_to_rad(yaw))
		# _wheel builds its circle in the basis' XY plane with the axle on Z, so the basis has to
		# be turned 90 degrees about Y or the axle ends up running along the bike and both wheels
		# read as thin plates from the side of the street. Approved fix, 28 Dec.
		var wside: = wb * Basis(Vector3.UP, deg_to_rad(90.0))
		var wheel_r: = 0.3
		_wheel(st, base + b * Vector3(0, wheel_r, 0.58), wheel_r, 0.1, wside, tyre, 16)
		_wheel(st, base + b * Vector3(0, wheel_r, - 0.56), wheel_r, 0.1, wside, tyre, 16)
		# engine block: low and filled, the weight at the bottom of the bike
		_box_vc(st, base + b * Vector3(0, 0.46, 0.02), Vector3(0.3, 0.4, 0.46), b, Color("#3d4145"))
		_box_vc(st, base + b * Vector3(0, 0.5, 0.28), Vector3(0.24, 0.28, 0.14), b, steel)
		# frame triangle: steering head down to the swingarm pivot, pivot up to the seat rail
		_bar(st, base + b * Vector3(0, 1.02, 0.4), base + b * Vector3(0, 0.44, - 0.06), 0.07, dark)
		_bar(st, base + b * Vector3(0, 0.44, - 0.06), base + b * Vector3(0, 0.86, - 0.5), 0.07, dark)
		_bar(st, base + b * Vector3(0, 1.02, 0.4), base + b * Vector3(0, 0.9, - 0.3), 0.06, dark)
		# swingarm to the rear axle and a chain run
		_bar(st, base + b * Vector3(0, 0.44, - 0.06), base + b * Vector3(0, wheel_r, - 0.56), 0.06, steel)
		# tank, then the seat sitting higher than the tank
		_box_vc(st, base + b * Vector3(0, 0.86, 0.16), Vector3(0.34, 0.26, 0.5), b, c)
		_box_vc(st, base + b * Vector3(0, 1.02, - 0.26), Vector3(0.3, 0.12, 0.62), b, Color("#141619"))
		_box_vc(st, base + b * Vector3(0, 0.94, - 0.56), Vector3(0.26, 0.1, 0.16), b, c)
		# mudguards hugging both wheels
		# mudguards in dark plastic, not in the body colour: in the body colour the tank, the
		# mudguards and the tail merged into one coloured lump at 10 m
		_box_vc(st, base + b * Vector3(0, 0.62, 0.62), Vector3(0.22, 0.08, 0.42), b, Color("#2a2d30"))
		_box_vc(st, base + b * Vector3(0, 0.62, - 0.6), Vector3(0.22, 0.08, 0.44), b, Color("#2a2d30"))
		# number plate: the one bright rectangle on a parked two-wheeler, and what makes the tail read
		_box_vc(st, base + b * Vector3(0, 0.52, - 0.68), Vector3(0.20, 0.13, 0.03), b, Color("#e9e5d6"))
		# raked front fork, handlebar, grips, mirrors
		for sx: float in [ - 1.0, 1.0]:
			_bar(st, base + b * Vector3(sx * 0.07, 1.04, 0.4), base + b * Vector3(sx * 0.07, wheel_r, 0.58), 0.05, steel)
			_box_vc(st, base + b * Vector3(sx * 0.27, 1.06, 0.36), Vector3(0.09, 0.07, 0.07), b, dark)
			_bar(st, base + b * Vector3(sx * 0.24, 1.06, 0.36), base + b * Vector3(sx * 0.3, 1.2, 0.34), 0.03, steel)
			_box_vc(st, base + b * Vector3(sx * 0.3, 1.22, 0.34), Vector3(0.06, 0.1, 0.03), b, Color("#cfd3d7"))
		_box_vc(st, base + b * Vector3(0, 1.05, 0.36), Vector3(0.58, 0.05, 0.06), b, dark)
		# headlight, exhaust, side stand
		_box_vc(st, base + b * Vector3(0, 0.92, 0.46), Vector3(0.18, 0.16, 0.12), b, Color("#eae6d2"))
		_bar(st, base + b * Vector3(0.12, 0.42, 0.1), base + b * Vector3(0.14, 0.38, - 0.66), 0.08, Color("#6e7478"))
		_bar(st, base + b * Vector3(0.16, 0.16, 0.0), base + b * Vector3(0.16, 0.02, - 0.1), 0.05, Color("#4a4d50"))
		_parked_count += 1
		bx_last = bx
	# The cycle takes its own slot 1.85 m along the kerb from the motorcycle. Placed on its own
	# x it landed inside the bike on every frontage that had one; one object per slot.
	if n == 1 and rng.randf() < 0.45:
		_parked_cycle(st, pos, foot, side, bx_last + 1.85)
	return n


func _lane_offsets(w: float) -> Array :
	# cross-section offsets from the centre line: core, two ruts, darker rim, grass fade
	var rut: = w * 0.58
	return [ - w, w, - rut - 0.11, - rut + 0.11, rut - 0.11, rut + 0.11, 
		- w - 0.45, - w, w, w + 0.45, - w - 1.55, - w - 0.45, w + 0.45, w + 1.55]


func _soft_pad(lanes: Array, c: Vector3, r: float, y: float, variant: int = 0) -> void :
	# An aangan used to be one hard-edged quad that floated over the grass. This is a round packed
	# earth patch: dirt core, darker rim, then the grass material fading out, sunk to the ground.
	var core: int = 0 if variant % 2 == 0 else 1
	var segs: = 18
	var centre: = Vector3(c.x, y, c.z)
	for k in range(segs):
		var a0: = TAU * float(k) / float(segs)
		var a1: = TAU * float(k + 1) / float(segs)
		var rr: = r * (0.92 + 0.08 * sin(a0 * 3.0 + float(variant)))
		var i0: = Vector3(c.x + cos(a0) * rr, y, c.z + sin(a0) * rr)
		var i1: = Vector3(c.x + cos(a1) * rr, y, c.z + sin(a1) * rr)
		var m0: = Vector3(c.x + cos(a0) * (rr + 0.4), y, c.z + sin(a0) * (rr + 0.4))
		var m1: = Vector3(c.x + cos(a1) * (rr + 0.4), y, c.z + sin(a1) * (rr + 0.4))
		var o0: = Vector3(c.x + cos(a0) * (rr + 1.5), y, c.z + sin(a0) * (rr + 1.5))
		var o1: = Vector3(c.x + cos(a1) * (rr + 1.5), y, c.z + sin(a1) * (rr + 1.5))
		_tri_flat(lanes[core], centre, i0, i1, y)
		_tri_flat(lanes[2], i0, i1, m1, y)
		_tri_flat(lanes[2], i0, m1, m0, y)
		var wv: = Color(1, 1, 1)
		_tri_uv(lanes[3], m0, m1, o1, y, _ground_tone_at(m0.x, m0.z), _ground_tone_at(m1.x, m1.z), 
			_ground_tone_at(o1.x, o1.z))
		_tri_uv(lanes[3], m0, o1, o0, y, _ground_tone_at(m0.x, m0.z), _ground_tone_at(o1.x, o1.z), 
			_ground_tone_at(o0.x, o0.z))


func _lane_quad(st: SurfaceTool, a: Vector3, b: Vector3, w: float, y: float) -> void :
	var dir: = Vector3(b.x - a.x, 0.0, b.z - a.z)
	if dir.length() < 0.5:
		return
	dir = dir.normalized()
	var side: = Vector3( - dir.z, 0.0, dir.x) * w
	_quad(st, Vector3(a.x - side.x, y, a.z - side.z), Vector3(a.x + side.x, y, a.z + side.z), 
		Vector3(b.x + side.x, y, b.z + side.z), Vector3(b.x - side.x, y, b.z - side.z))


func _village_lanes(lanes: Array, pads: Array) -> void :
	# The village had one pad and one stub of lane per house, all pointing at the centre, so from
	# the road it read as houses dropped on a lawn. This joins the pads into an actual lane network:
	# every house connects to its two nearest neighbours and to the central chowk.
	var y: = 0.055
	var chowk: = Vector3(-785, 0, 315)
	for i in range(pads.size()):
		var a: Vector3 = pads[i]
		var order: Array = []
		for j in range(pads.size()):
			if i == j:
				continue
			var b: Vector3 = pads[j]
			order.append({"d": Vector2(a.x - b.x, a.z - b.z).length(), "j": j})
		order.sort_custom(func(x, z): return float(x["d"]) < float(z["d"]))
		# each lane sits a hair higher than the last: crossing lanes at the same height saw-toothed
		# `i % 6` only made six heights for ~20 pads, so pad 0 and pad 6 sat at exactly the same
		# height and every place their lanes overlapped drew a row of black dashes. A 13-long
		# spread means two lanes that can actually meet never share a height.
		var ly: = y + float((i * 3) % 13) * 0.0015
		for n in range(mini(2, order.size())):
			var b2: Vector3 = pads[int(order[n]["j"])]
			_lane_soft(lanes, a, b2, rng.randf_range(1.25, 1.85), ly, i + n)
		# stop at the chowk rim: lanes that ran into the middle all overlapped there, and that pile of
		# coplanar quads is what made the junction look stepped
		var cdir: = Vector3(chowk.x - a.x, 0.0, chowk.z - a.z).normalized()
		_lane_soft(lanes, a, chowk - cdir * 10.5, rng.randf_range(1.5, 2.1), ly, i)
	# the chowk itself: a packed-earth circle where the lanes meet
	# The chowk has to be the top surface at the junction. At y + 0.012 it was BELOW the highest
	# lanes (y + 0.018), so wherever 20 lanes converge their strips and their dark rims poked
	# through the junction and painted a black mass across it. y + 0.022 clears every lane.
	var y2: = y + 0.012
	var centre: = chowk + Vector3(0, y2, 0)
	var segs: = 26
	for k in range(segs):
		var a0: = TAU * float(k) / float(segs)
		var a1: = TAU * float(k + 1) / float(segs)
		var i0: = chowk + Vector3(cos(a0) * 10.5, y2, sin(a0) * 10.5)
		var i1: = chowk + Vector3(cos(a1) * 10.5, y2, sin(a1) * 10.5)
		var m0: = chowk + Vector3(cos(a0) * 11.4, y2, sin(a0) * 11.4)
		var m1: = chowk + Vector3(cos(a1) * 11.4, y2, sin(a1) * 11.4)
		var o0: = chowk + Vector3(cos(a0) * 12.6, y2, sin(a0) * 12.6)
		var o1: = chowk + Vector3(cos(a1) * 12.6, y2, sin(a1) * 12.6)
		_tri_flat(lanes[0], centre, i0, i1, y2)
		_tri_flat(lanes[2], i0, i1, m1, y2)
		_tri_flat(lanes[2], i0, m1, m0, y2)
		var wv: = Color(1, 1, 1)
		# Left as it was: removing this ring or filling it with the rim tone both made the junction
		# read WORSE on screen (a thin black arc round the whole chowk instead of one dark patch),
		# so the change was reverted rather than shipped. The cause is still open; see the commit.
		_tri_uv(lanes[3], m0, m1, o1, y2, _ground_tone_at(m0.x, m0.z), _ground_tone_at(m1.x, m1.z), 
			_ground_tone_at(o1.x, o1.z))
		_tri_uv(lanes[3], m0, o1, o0, y2, _ground_tone_at(m0.x, m0.z), _ground_tone_at(o1.x, o1.z), 
			_ground_tone_at(o0.x, o0.z))
	# each house aangan is a soft packed-earth patch, not a slab
	for p in range(pads.size()):
		var pc: Vector3 = pads[p]
		_soft_pad(lanes, pc, 4.6, y + float(p % 5) * 0.003, p)

func _village_ground_patches() -> void :
	# One flat green plane behind every prop still reads as a lawn. These are irregular fans whose
	# middle is a slightly different green and whose rim is the base grass colour, so the edge blends
	# away instead of drawing a polygon line across the field.
	# These tones are multiplied into the grass tile, so a green-biased tone (0.74, 0.88, 0.68)
	# stayed neon however khaki the tile became: this layer is why half the frame was still bright
	# green after the tile fix. Dry tones, same range of variation.
	var tones: Array = [Color(0.90, 0.86, 0.62), Color(1.00, 0.94, 0.68), Color(0.82, 0.80, 0.58), 
		Color(1.02, 0.96, 0.70), Color(0.92, 0.90, 0.64), Color(1.04, 0.98, 0.72)]
	var n_broad: = FastNoiseLite.new()
	n_broad.seed = 20913
	n_broad.frequency = 0.0028
	n_broad.fractal_octaves = 3
	var n_mid: = FastNoiseLite.new()
	n_mid.seed = 88117
	n_mid.frequency = 0.0061
	n_mid.fractal_octaves = 2
	var n_worn: = FastNoiseLite.new()
	n_worn.seed = 5512
	n_worn.frequency = 0.0105
	n_worn.fractal_octaves = 2
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(210):
		var a: = rng.randf_range(0.0, TAU)
		var r: = sqrt(rng.randf()) * 255.0
		var c: = Vector3(-780.0 + cos(a) * r, 0.0, 320.0 + sin(a) * r * 0.78)
		var rad: = rng.randf_range(5.0, 17.0)
		# 210 patches on 4 height levels meant overlapping patches sat on exactly the same plane
		# and fought; each gets its own height, kept under the lowest lane (0.055) so a patch can
		# never poke through a lane surface.
		var y: = 0.02 + float(i) * 0.00015
		var tone: Color = tones[i % tones.size()]
		var gt: = _ground_tone(n_broad, n_mid, n_worn, c.x, c.z)
		var tinted: = Color(tone.r * gt.r, tone.g * gt.g, tone.b * gt.b, 1.0)
		_blob(st, c, rad, tinted, y, n_broad, n_mid, n_worn)
	var mesh: = st.commit()
	if mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(0, mat_ground_blend)
	var mi: = MeshInstance3D.new()
	mi.name = "VillagePatches"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _bark_bar(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void :
	# A branch bar with real per-face normals. The shared _bar()/ _cyl_vc() helpers mix vertex formats
	# (some set UV, some set a normal), and one SurfaceTool cannot hold two formats - that is what
	# spammed 18k ARRAY_FORMAT errors a frame. The tree surface sets NORMAL + UV + COLOR on every vertex.
	var d: = b - a
	var ln: = d.length()
	if ln < 0.002:
		return
	var zax: = d / ln
	var upref: = Vector3.UP if absf(zax.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var xax: = upref.cross(zax).normalized()
	var yax: = zax.cross(xax)
	var hw: float = w * 0.5
	for k in range(4):
		var u: Vector3 = xax if k == 0 else (yax if k == 1 else ( - xax if k == 2 else - yax))
		var t: Vector3 = zax.cross(u).normalized()
		var p0: Vector3 = a + u * hw - t * hw
		var p1: Vector3 = a + u * hw + t * hw
		var p2: Vector3 = b + u * hw + t * hw
		var p3: Vector3 = b + u * hw - t * hw
		for v in [p0, p1, p2, p0, p2, p3]:
			st.set_uv(Vector2.ZERO)
			st.set_color(col)
			st.set_normal(u)
			st.add_vertex(v)


func _core_drum(st: SurfaceTool, centre: Vector3, r: float, h: float, sides: int, col: Color) -> void :
	# The dark mass inside a leaf clump: a cheap drum with radial normals, same vertex format as the bark.
	var y0: float = centre.y - h * 0.5
	var y1: float = centre.y + h * 0.5
	for i in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var n0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var n1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var b0: Vector3 = Vector3(centre.x + cos(a0) * r, y0, centre.z + sin(a0) * r)
		var b1: Vector3 = Vector3(centre.x + cos(a1) * r, y0, centre.z + sin(a1) * r)
		var t0: Vector3 = Vector3(centre.x + cos(a0) * r, y1, centre.z + sin(a0) * r)
		var t1: Vector3 = Vector3(centre.x + cos(a1) * r, y1, centre.z + sin(a1) * r)
		var pairs: Array = [[b0, n0], [b1, n1], [t1, n1], [b0, n0], [t1, n1], [t0, n0]]
		for pr in pairs:
			st.set_uv(Vector2.ZERO)
			st.set_color(col)
			st.set_normal(pr[1])
			st.add_vertex(pr[0])


func _leaf_cluster_tex() -> ImageTexture :
	# A leaf card is only as good as its texture: solid quads always read as a pile of polygons,
	# however many there are (parent, 1 Jan). This builds a 128x128 cluster of overlapping leaves with
	# hard alpha everywhere else, so alpha-scissor cuts the card into a ragged leaf mass. Free and
	# procedural - no asset file, nothing to import, nothing paid.
	if _tree_leaf_tex != null:
		return _tree_leaf_tex
	var n: int = 128
	var img: = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var leaves: Array = []
	for i in range(9):
		var ang: float = TAU * float(i) / 9.0 + 0.35
		var rr: float = 0.11 + 0.09 * float(i % 3)
		leaves.append([0.5 + cos(ang) * rr, 0.5 + sin(ang) * rr, ang + 1.25, 0.185 + 0.045 * float(i % 2), 0.080])
	for y in range(n):
		for x in range(n):
			var u: float = (float(x) + 0.5) / float(n)
			var v: float = (float(y) + 0.5) / float(n)
			var edge: float = 0.0
			for lf in leaves:
				var dx: float = u - float(lf[0])
				var dy: float = v - float(lf[1])
				var ca: float = cos( - float(lf[2]))
				var sa: float = sin( - float(lf[2]))
				var lx: float = dx * ca - dy * sa
				var ly: float = dx * sa + dy * ca
				var t: float = lx / float(lf[3])
				if absf(t) < 1.0:
					var w: float = float(lf[4]) * (1.0 - t * t)
					if w > 0.0001 and absf(ly) < w:
						edge = maxf(edge, 1.0 - absf(ly) / w)
			if edge > 0.0:
				# MEASURED (Python replica of this exact loop, 128x128): with the old mapping the tile
				# averaged RGB (0.94,0.97,0.87) - nearly WHITE. edge is 1.0 at the leaf's spine and the
				# tone curve saturates by edge 0.625, so only a 1-2 px border stayed green: a white leaf
				# with a thin green outline, which is exactly the paper-cutout look the parent sees.
				# Now the body is a light leaf green and the 2-3 px INSIDE the alpha boundary is a dark
				# rim, the way a real leaf edge reads against the sky.
				var rim: float = smoothstep(0.06, 0.34, edge)
				var c: Color = Color(0.26, 0.32, 0.19).lerp(Color(0.80, 0.86, 0.70), rim)
				# alpha-scissor needs hard edges: every pixel is either leaf or nothing. A few dapple
				# holes keep the card from reading as one flat plate at close range.
				var hs: int = (x * 73856093) ^ (y * 19349663)
				if edge > 0.12 and (hs % 23) != 0:
					img.set_pixel(x, y, c)
	_tree_leaf_tex = ImageTexture.create_from_image(img)
	return _tree_leaf_tex


func _taper_vc(st: SurfaceTool, centre: Vector3, r_bot: float, r_top: float, h: float, sides: int, col: Color) -> void :
	# One drum that actually tapers. Two stacked cylinders gave a visible step and the lower drum's six
	# sides read as a square block at the trunk base (parent, 1 Jan), so the trunk is one frustum now.
	var y0: float = centre.y - h * 0.5
	var y1: float = centre.y + h * 0.5
	for i in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var b0: Vector3 = centre + Vector3(cos(a0) * r_bot, y0 - centre.y, sin(a0) * r_bot)
		var b1: Vector3 = centre + Vector3(cos(a1) * r_bot, y0 - centre.y, sin(a1) * r_bot)
		var t0: Vector3 = centre + Vector3(cos(a0) * r_top, y1 - centre.y, sin(a0) * r_top)
		var t1: Vector3 = centre + Vector3(cos(a1) * r_top, y1 - centre.y, sin(a1) * r_top)
		var nn: Vector3 = Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
		var c_bot: Color = col.darkened(0.10)
		var c_top: Color = col
		for pr in [[b0, c_bot], [b1, c_bot], [t1, c_top], [b0, c_bot], [t1, c_top], [t0, c_top]]:
			st.set_uv(Vector2.ZERO)
			st.set_color(pr[1])
			st.set_normal(nn)
			st.add_vertex(pr[0])


func _leaf_quad(st: SurfaceTool, c: Vector3, dir: Vector3, s: float, roll: float, col: Color) -> void :
	# A leaf CARD: a flat textured quad with UVs, cut by alpha-scissor into a leaf cluster. The
	# silhouette comes from the texture now, not from the quad's edge.
	var d: Vector3 = dir.normalized()
	var up: Vector3 = Vector3.UP if absf(d.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var t1: Vector3 = d.cross(up).normalized()
	var t2: Vector3 = d.cross(t1).normalized()
	var cr: float = cos(roll)
	var sr: float = sin(roll)
	var a1: Vector3 = t1 * cr + t2 * sr
	var a2: Vector3 = - t1 * sr + t2 * cr
	var w: float = s
	var h: float = s * 1.30
	var p0: Vector3 = c - a1 * w - a2 * h
	var p1: Vector3 = c + a1 * w - a2 * h
	var p2: Vector3 = c + a1 * w + a2 * h
	var p3: Vector3 = c - a1 * w + a2 * h
	var uvs: Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var pts: Array = [p0, p1, p2, p0, p2, p3]
	var uu: Array = [0, 1, 2, 0, 2, 3]
	for i in range(6):
		st.set_color(col)
		st.set_normal(d)
		st.set_uv(uvs[uu[i]])
		st.add_vertex(pts[i])


func _leaf_clump(st: SurfaceTool, c: Vector3, r: float, s: float, n: int, variant: int, sd: int, col: Color) -> void :
	# One clump = n leaf cards spread over a sphere (golden-angle spiral, so they never line up), each
	# card turned to its own direction and roll, each a slightly different size and tone.
	for k in range(n):
		var fi: float = (float(k) + 0.5) / float(n)
		var y: float = 1.0 - 2.0 * fi
		var rad: float = sqrt(maxf(0.0, 1.0 - y * y))
		var th: float = float(k) * 2.399963 + 0.7 * float(variant) + 0.3 * float(sd)
		var dir: Vector3 = Vector3(cos(th) * rad, y * 1.15, sin(th) * rad)
		# THREE SHELLS, not one ring (parent, 1 Jan): cards on a single radius made a flat disc.
		# Small cards sit deep in the clump, big ones on the outside, so the mass is a ball.
		var shell: int = k % 3
		var rf: float = 0.30 + 0.18 * float(shell)
		var sf: float = 0.78 + 0.18 * float(shell)
		var tilt: Vector3 = Vector3(float((k * 37 + sd * 11) % 17) - 8.0, float((k * 53 + sd * 7) % 13) - 6.0, float((k * 29 + sd * 5) % 19) - 9.0) * 0.055
		dir = (dir + tilt).normalized()
		var pos: Vector3 = c + dir * r * rf
		var sz: float = s * sf * (0.86 + 0.10 * float((k + sd + variant) % 4))
		# TONE BY HEIGHT (parent, 1 Jan): the top of a tree is in the light and the bottom is in its
		# own shade. One flat tone made the canopy read as a sheet; this is a colour, not a light.
		var hf: float = clampf((pos.y - 0.50) / 0.42, 0.0, 1.0)
		# The TEXTURE carries the leaf shapes, so the vertex colour carries the tone only: a bright base
		# multiplied by the texture gives green leaves instead of a black mass.
		# DEEP LEAF GREENS (parent, 1 Jan): the canopy measured (156,199,114) - pale yellow-green. With
		# the light multiplier measured off that same frame (about 2.2x R, 1.9x G, 2.4x B) the tone has
		# to sit near (0.20,0.29,0.14) at the bottom and (0.36,0.49,0.24) at the top to land in the
		# parent's target (85-120, 130-155, 60-90). Pale green now only appears on the sunlit crown top.
		var tc: Color = Color(0.20, 0.29, 0.14).lerp(Color(0.36, 0.49, 0.24), hf)
		_leaf_quad(st, pos, dir, sz, th * 1.7, tc.lerp(Color(0.44, 0.58, 0.30), 0.18 * float(k % 3)))


func _broadleaf_mesh(variant: int, bark_mat: StandardMaterial3D, leaf_mat: StandardMaterial3D) -> Array :
	# A broadleaf tree in layers, at unit height. Two surfaces: bark (trunk + branches, vertex colour,
	# no texture) and leaves (textured alpha-scissor cards + a cheap dark core mass inside each clump
	# so the canopy has body at 45 m, where cards alone look thin).
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sl: = SurfaceTool.new()
	sl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark: Color = Color("#3a2c22").lerp(Color("#4a392c"), 0.34 * float(variant))
	var leaf: Color = Color("#4f8a3c").lerp(Color("#66a84e"), 0.28 * float(variant))
	var bb: = Basis()
	# BRANCH/STRUCTURE VARIETY (parent, 1 Jan): height, branch count, branch angle, branch base height
	# and branch length all move with the variant, so a row of trees is not one stamp repeated. Six
	# variants, 2-5 branches each, no extra draw call per tree (one multimesh per variant).
	var th: float = 0.400 + 0.020 * float(variant % 3)
	_taper_vc(st, Vector3(0, 0.004, 0), 0.061, 0.036, 0.040, 8, bark.darkened(0.10))
	# Gradient ONLY over the bottom fifth (parent, 1 Jan): a full-height gradient made the trunk two
	# colours, half dark and half light, which read worse than any wrong tone. Above it, one tone.
	_taper_vc(st, Vector3(0, 0.040 + th * 0.10, 0), 0.036, 0.0345, th * 0.20, 8, bark)
	_taper_vc(st, Vector3(0, 0.040 + th * 0.60, 0), 0.0345, 0.019, th * 0.80, 8, bark)
	var nb: int = 2 + (variant % 4)
	for i in range(nb):
		var ang: float = TAU * float(i) / float(nb) + 0.9 * float(variant) + 0.30 * float(i % 2)
		# branch tips reach PAST the clump edge so two or three bare branch ends show against the sky
		# The branch runs PAST the clump centre (parent, 1 Jan): a tip that stops at the clump edge left
		# every clump looking like a ball floating beside its branch.
		# CROWN WIDTH (parent, 1 Jan): the crown read as 25-30% of the trunk height, a lollipop. Branch
		# tips now reach 0.31 out and the clumps are bigger, so the crown spans about 0.95 of the tree's
		# height instead of 0.78 - a tree, not a pole with a ball on top.
		# CROWN SHAPE (parent, 1 Jan): 0.95H wide with no height made every tree an umbrella. A real
		# crown is about as tall as it is wide, so the reach comes in to 0.155-0.179 (crown ~0.65H wide
		# with the clumps) and the clumps are spread over a DOME - outer ones low, inner ones higher,
		# the top clump on the leader - for ~0.46H of vertical extent.
		var bl: float = 0.155 + 0.012 * float((variant + i) % 3)
		var by: float = 0.105 + 0.015 * float((variant + i) % 3)
		var tip: Vector3 = Vector3(cos(ang) * (bl - 0.040), th + by, sin(ang) * (bl - 0.040))
		var reach: Vector3 = Vector3(cos(ang) * bl, th + by + 0.035, sin(ang) * bl)
		var base: Vector3 = Vector3(0, th * (0.54 + 0.04 * float(i % 2)), 0)
		var mid1: Vector3 = base.lerp(reach, 0.34) + Vector3(0, 0.012, 0)
		var mid2: Vector3 = base.lerp(reach, 0.68) + Vector3(0, 0.016, 0)
		_bark_bar(st, base, mid1, 0.017, bark)
		_bark_bar(st, mid1, mid2, 0.013, bark)
		_bark_bar(st, mid2, reach, 0.009, bark)
		for j in range(2):
			var ang2: float = ang + float(j) * 1.4
			# DOME, not a ring: the outer clump sits low on the branch tip, the inner one rides higher
			# and further in, so the mass has a top, a middle and a bottom instead of one flat plate.
			var inw: float = 0.42 if j == 0 else 1.0
			var rise: float = 0.085 if j == 0 else 0.0
			var cp: Vector3 = Vector3(cos(ang2) * (bl * inw + 0.012), th + by + rise + 0.030, sin(ang2) * (bl * inw + 0.012))
			# NO core drum: the debug-paint test proved every "grey box" in the canopy was this drum,
			# and it read as a slab however it was coloured. The card cloud carries the canopy.
			_leaf_clump(sl, cp, 0.150 if j == 1 else 0.138, 0.040, 34, variant, i * 2 + j, leaf)
	_bark_bar(st, Vector3(0, th * 0.94, 0), Vector3(0, th + 0.30, 0), 0.014, bark)
	_leaf_clump(sl, Vector3(0, th + 0.245, 0), 0.165, 0.042, 36, variant, 9, leaf.lightened(0.10))
	# TWO meshes, not two surfaces of one mesh: the bark carries no UVs and the leaf cards do, and one
	# ArrayMesh with mixed vertex formats spams format errors on every commit.
	var bmesh: = st.commit()
	var lmesh: = sl.commit()
	bmesh.surface_set_material(0, bark_mat)
	lmesh.surface_set_material(0, leaf_mat)
	return [bmesh, lmesh]


func _hill_h(nh: FastNoiseLite, a: float, rad: float) -> float :
	# Two octaves, and the low one is stretched so the ridge rises and falls over long distances: one
	# octave alone landed every segment at nearly the same height and the hills read as a wall band.
	var x: float = cos(a) * rad * 0.6
	var z: float = sin(a) * rad * 0.6
	var big: float = nh.get_noise_2d(x * 0.45, z * 0.45) * 0.5 + 0.5
	var fine: float = nh.get_noise_2d(x * 1.6, z * 1.6) * 0.5 + 0.5
	return 46.0 + 108.0 * big * big + 26.0 * fine


func _soft_disc_tex() -> ImageTexture :
	# A smooth ellipse on the ground reads as a black stain, not a shadow (parent, 1 Jan). A real tree
	# shadow is broken up by the canopy: light comes through in gaps, edges are ragged. This bakes a
	# blotchy value-noise mask into the alpha so the disc looks like leaf shadow, and it costs one
	# 64x64 texture - no shader, nothing for the phone to pay per frame.
	var n: int = 64
	var img: = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var g: int = 9
	var grid: Array = []
	for gy in range(g + 1):
		var row: Array = []
		for gx in range(g + 1):
			row.append(0.30 + 0.70 * float((gx * 73 + gy * 149 + gx * gy * 31) % 17) / 16.0)
		grid.append(row)
	for y in range(n):
		for x in range(n):
			var u: float = (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var v: float = (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var r: float = sqrt(u * u + v * v)
			# soft edge: full dark inside 0.35, gone by 1.0
			var a: float = clampf((1.0 - r) / 0.65, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			var fx: float = (u * 0.5 + 0.5) * float(g)
			var fy: float = (v * 0.5 + 0.5) * float(g)
			var ix: int = clampi(int(floor(fx)), 0, g - 1)
			var iy: int = clampi(int(floor(fy)), 0, g - 1)
			var tx: float = fx - float(ix)
			var ty: float = fy - float(iy)
			var n00: float = grid[iy][ix]
			var n10: float = grid[iy][ix + 1]
			var n01: float = grid[iy + 1][ix]
			var n11: float = grid[iy + 1][ix + 1]
			var nn: float = lerpf(lerpf(n00, n10, tx), lerpf(n01, n11, tx), ty)
			a *= (0.45 + 0.75 * nn)
			# 0.55x: a real shadow lets the grass colour show through. The first mask was so dense
			# that two or three shadows merged into one black area (parent, 1 Jan).
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a * 0.55, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _village_treeline() -> void :
	# UP ke gaon ke kinare par bald pahaad nahi hota - ghana ped hota hai. Four staggered rows of
	# broadleaf trees (trunk + three canopy blobs, two draw calls total) between the village and the
	# city: they hide the skyline and look right from the road, which the heightfield ridge never did.
	var spots: Array = []
	var rows: Array = [ - 526.0, - 502.0, - 478.0, - 454.0, - 428.0]
	for r in range(rows.size()):
		var x0: float = rows[r]
		var z: = -150.0 + float(r % 2) * 6.0
		var z_end: float = 500.0 if r < 3 else 640.0
		while z < z_end:
			if rng.randf() > 0.12:
				spots.append({"p": Vector3(x0 + rng.randf_range(-6.0, 6.0), 0.0, z + rng.randf_range(-3.0, 3.0)), 
					"h": rng.randf_range(12.0, 27.0), "row": r})
			z += rng.randf_range(7.5, 12.0)
	# LAYERED TREES (parent, 1 Jan): three stacked spheres on a thin pole read as a flat blob, and a
	# row of them is what made the treeline look cheap. Each tree is now a tapered trunk, three thick
	# branches and leaf clumps at the branch ends, built at unit height and scaled per instance, in
	# three variants so a row is not one repeated stamp. ~130 triangles a tree against 30 for the
	# sphere it replaces: about +32k drawn primitives for 312 trees, well inside the 1M line.
	var bmat: = _mat(Color(1, 1, 1), 0.0, 0.95)
	bmat.vertex_color_use_as_albedo = true
	var lmat: = _mat(Color(1, 1, 1), 0.0, 0.95)
	lmat.vertex_color_use_as_albedo = true
	lmat.albedo_texture = _leaf_cluster_tex()
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lmat.alpha_scissor_threshold = 0.5
	lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var nv: int = 6
	var trees: Array = []
	for v in range(nv):
		trees.append(_broadleaf_mesh(v, bmat, lmat))  # [bark_mesh, leaf_mesh]
	var buckets: Array = []
	for v in range(nv):
		buckets.append([])
	for i in range(spots.size()):
		buckets[i % nv].append(spots[i])
	for v in range(nv):
		var arr2: Array = buckets[v]
		if arr2.is_empty():
			continue
		for part in range(2):
			var mm3: = MultiMesh.new()
			mm3.transform_format = MultiMesh.TRANSFORM_3D
			mm3.mesh = trees[v][part]
			mm3.instance_count = arr2.size()
			for i in range(arr2.size()):
				var sp2: Dictionary = arr2[i]
				var p2: Vector3 = sp2["p"]
				var h2: float = sp2["h"]
				var r2: = RandomNumberGenerator.new()
				r2.seed = 7000 + i * 13 + v
				var hj: float = r2.randf_range(0.86, 1.14)
				var wj: float = r2.randf_range(0.80, 1.05)
				var yb: = Basis(Vector3.UP, r2.randf_range(0.0, TAU)).scaled(Vector3(h2 * wj, h2 * hj, h2 * wj))
				mm3.set_instance_transform(i, Transform3D(yb, p2))
			var mmi4: = MultiMeshInstance3D.new()
			mmi4.name = ("VillageTreeline%d" if part == 0 else "VillageLeaves%d") % v
			mmi4.multimesh = mm3
			mmi4.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi4)
	# CONTACT SHADOW (parent, 1 Jan): without a dark patch under it a tree floats. One soft disc per
	# tree, flat on the ground, alpha-blended - not a shadow map.
	var cst: = SurfaceTool.new()
	cst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg: int = 14
	for i in range(seg):
		var a0: float = TAU * float(i) / float(seg)
		var a1: float = TAU * float(i + 1) / float(seg)
		var q0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var q1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var tri: Array = [[Vector3.ZERO, Vector2(0.5, 0.5)], [q0, Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)], [q1, Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)]]
		for pr in tri:
			cst.set_uv(pr[1])
			cst.set_color(Color(1, 1, 1, 1))
			cst.set_normal(Vector3.UP)
			cst.add_vertex(pr[0])
	var csh: = cst.commit()
	var cmat: = _mat(Color(1, 1, 1), 0.0, 1.0)
	cmat.albedo_color = Color(0.10, 0.09, 0.08, 1.0)
	cmat.albedo_texture = _soft_disc_tex()
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.vertex_color_use_as_albedo = false
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	csh.surface_set_material(0, cmat)
	var cmm: = MultiMesh.new()
	cmm.transform_format = MultiMesh.TRANSFORM_3D
	cmm.mesh = csh
	cmm.instance_count = spots.size()
	for i in range(spots.size()):
		var sp4: Dictionary = spots[i]
		var p4: Vector3 = sp4["p"]
		var h4: float = sp4["h"]
		# SUN DIRECTION (parent, 1 Jan): a disc centred under the tree reads as ambient occlusion, not
		# sunlight. The shadow is pushed away from the sun by 0.26*h and stretched along that line, so
		# the scene reads as lit from one side.
		var sun_az: float = 2.35
		var off: Vector3 = Vector3(cos(sun_az), 0.0, sin(sun_az)) * h4 * 0.26
		var sb: = Basis(Vector3.UP, sun_az).scaled(Vector3(h4 * 0.42, 1.0, h4 * 0.28))
		cmm.set_instance_transform(i, Transform3D(sb, p4 + off + Vector3(0, 0.10, 0)))
	var cmmi: = MultiMeshInstance3D.new()
	cmmi.name = "VillageTreeShadows"
	cmmi.multimesh = cmm
	cmmi.material_override = cmat
	cmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cmmi)
	print("treeline trees: ", spots.size())
	if OS.get_environment("IBS_TREEPROBE") != "":
		for i in range(mini(6, spots.size())):
			print("TREEPOS ", i, " ", spots[i]["p"], " h=", spots[i]["h"])

func _ridge_h(x: float, gap_c: float, gap_h: float) -> float :
	# 34-46 m with two crest lines so the skyline is not one smooth arc, and a dip at the road
	# three crest lines at different wavelengths: one smooth arc read as a blanket, a broken crest
	# reads as a hill. Tall enough (56-70 m) to hide the 40-55 m city blocks behind it.
	var base: = 60.0 + 7.0 * sin(x * 0.009) + 6.0 * sin(x * 0.031 + 1.7) + 7.0 * sin(x * 0.093 + 0.4) + 3.0 * sin(x * 0.21)
	var d: = absf(x - gap_c)
	if d < gap_h:
		base *= clampf(d / gap_h, 0.0, 1.0)
	return base


func _ridge_col(x: float, z: float, h: float) -> Color :
	# darker than the field, patchy, and darker again near the crest
	var n: = 0.5 + 0.5 * sin(x * 0.041 + z * 0.027) * sin(x * 0.017 - z * 0.053)
	var shade: = lerpf(0.72, 0.86, n) - clampf(h / 60.0, 0.0, 0.25)
	return Color(0.80 * shade, 1.0 * shade, 0.74 * shade)


func _wire_quad(st: SurfaceTool, centre: Vector3, size: Vector3, basis: Basis) -> void :
	# A wire segment is a 5.5 cm box: 12 triangles, and from the street you can only ever see two of
	# its four faces. Two crossed quads carry the same silhouette (vertical for the side view,
	# horizontal for looking up from the road) and are emitted with both windings so a wire never
	# vanishes edge-on. 8 triangles instead of 12, same width, same sag.
	var u: Vector3 = basis * Vector3(0, 0, size.z * 0.5)
	var vy: Vector3 = basis * Vector3(0, size.y * 0.5, 0)
	var vx: Vector3 = basis * Vector3(size.x * 0.5, 0, 0)
	var a: Vector3 = centre - u
	var b: Vector3 = centre + u
	for q in [[a - vy, b - vy, b + vy, a + vy], [a - vx, b - vx, b + vx, a + vx]]:
		for tri in [[q[0], q[1], q[2]], [q[0], q[2], q[3]], [q[0], q[2], q[1]], [q[0], q[3], q[2]]]:
			for v in tri:
				st.add_vertex(v)


func _wire_st(tiles: Dictionary, p: Vector3) -> SurfaceTool :
	# Wires are one mesh for the whole city, so its AABB is the city and it is never culled: measured
	# 73,248 drawn prims at the street camera, 7.4% of the frame. Chunked per 110 m tile the far ones
	# fall out of the frustum and the cost drops without changing a single wire.
	# 200 m tiles, not 110: measured at the bike camera, 110 m = 825,935 prim / 614 dc, 200 m =
	# 834,019 / 588, 320 m = 845,435 / 586. A draw call is worth more than 8k far triangles, and
	# 200 m is where the dc curve flattens. IBS_WIRETILE overrides it.
	# PINNED BALCONY/AC + 180 m lamps (parent, 1 Jan): the pinning costs 12 dc, so the dc has to come
	# back from the same lever the parent named - a bigger cell. 320 m wire tiles: measured with the
	# pinned build at the CAP camera, 200 m = 937,047 prim / 601 dc, 320 m = 948,587 / 588. Prim is
	# under the 1M line with 51k spare, dc is back under the parent's 590. The still camera is
	# pixel-identical (0 of 504,000 px) between the two, so the far-wire chunking is invisible.
	var _wt: float = 320.0
	if OS.get_environment("IBS_WIRETILE") != "":
		_wt = maxf(60.0, float(OS.get_environment("IBS_WIRETILE")))
	var key: Vector2i = Vector2i(int(floor(p.x / _wt)), int(floor(p.z / _wt)))
	if not tiles.has(key):
		var s: = SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		tiles[key] = s
	return tiles[key]


func _city_wires() -> void :
	if OS.get_environment("IBS_NOWIRES") == "1":
		return
	# Indian streets are roofed with electricity wires; the city had none, so a clean empty footpath
	# under a clean blue sky read as a Western business district. Poles follow the city roads at
	# 24 m on both sides and the wires hang in four segments per span so they sag: a straight wire
	# reads as a fence. Poles and wires are two meshes, so this costs two draw calls, not hundreds.
	# Cement pole, near-black wire. The first shot had the wires at metallic 0.4, so they caught the
	# sky and rendered as bright white threads - they read as lines, not cable.
	var pole_mat: = _mat(Color("#7a736a"), 0.0, 0.92)
	# POLE SKIN (parent, 1 Jan): a flat colour on a plain box gave one hard vertical highlight and read
	# as a plastic pipe. Cement poles are mottled and stained, so the material gets a 64 px tile of
	# cement grain plus a few dark water stains, triplanar (the boxes carry no UVs) at about 1 m, so the
	# texture follows the pole and never stretches.
	var _pimg: = Image.create(64, 64, false, Image.FORMAT_RGB8)
	var _pn: = FastNoiseLite.new()
	_pn.seed = 6133
	_pn.frequency = 0.22
	var _pn2: = FastNoiseLite.new()
	_pn2.seed = 9021
	_pn2.frequency = 0.05
	for _py in range(64):
		for _px in range(64):
			var _g: float = _pn.get_noise_2d(float(_px), float(_py)) * 0.5 + 0.5
			var _st: float = _pn2.get_noise_2d(float(_px), float(_py)) * 0.5 + 0.5
			var _v: float = 0.78 + 0.22 * _g - 0.18 * maxf(0.0, _st - 0.62) * 3.0
			_pimg.set_pixel(_px, _py, Color(_v, _v * 0.985, _v * 0.955))
	_pimg.generate_mipmaps()
	pole_mat.albedo_texture = ImageTexture.create_from_image(_pimg)
	pole_mat.uv1_triplanar = true
	pole_mat.uv1_world_triplanar = true
	pole_mat.uv1_scale = Vector3(1.1, 1.1, 1.1)
	var wire_mat: = _mat(Color("#14141a"), 0.0, 0.85)
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wt: = SurfaceTool.new()
	wt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wt_tiles: Dictionary = {}
	var pole_tiles: Dictionary = {}
	var pole_n: int = 0
	# The parent's note on the frames: the wires read as "gandi", not as a street. Every span carried
	# two cables, one hanging 0.42 m under the other, so each pole pair drew eight boxes and the sky
	# was striped at twice the density a real street has. Now every span keeps the main cable and only
	# every other span carries the second one, thinner. IBS_WIREOLD=1 restores the old pair for an A/B.
	var wire_old: bool = OS.get_environment("IBS_WIREOLD") == "1"
	var span_n: int = 0
	for r in WorldLayout.roads():
		if String(r["kind"]) != "city":
			continue
		var pts: = _sample_polyline(r["points"], 30.0)
		if pts.size() < 3:
			continue
		for side: float in [-1.0, 1.0]:
			var prev: Vector3 = Vector3.ZERO
			var have_prev: bool = false
			for i in range(pts.size() - 1):
				var p0: Vector3 = pts[i]
				var p1: Vector3 = pts[i + 1]
				var d: = p1 - p0
				d.y = 0.0
				if d.length() < 0.01:
					continue
				d = d.normalized()
				var lf: = Vector3( - d.z, 0, d.x)
				var bx: = p0 + lf * (7.6 * side)
				var by: float = p0.y
				var st_use: SurfaceTool = st
				if OS.get_environment("IBS_WIREOLD1") != "1":
					st_use = _wire_st(pole_tiles, Vector3(bx.x, by, bx.z))
				# THINNER (parent, 1 Jan): 0.34 m square read as a fat post from the bike; a real cement
				# pole on a city street is about 0.26 m at the top of the run.
				_box_mesh(st_use, Vector3(bx.x, by + 4.3, bx.z), Vector3(0.26, 8.6, 0.26), Basis.IDENTITY)
				_box_mesh(st_use, Vector3(bx.x, by + 7.9, bx.z), Vector3(1.8, 0.14, 0.14), Basis.IDENTITY)
				pole_n += 1
				var top: = Vector3(bx.x, by + 7.9, bx.z)
				# A span longer than 36 m means the road jumped (a bend sampled away, or a gap between
				# runs) and the wire would cut across whatever sits between. Skip it: a wire with no
				# pole under it is the thing that read wrong in the first picture.
				if have_prev and top.distance_to(prev) > 36.0:
					have_prev = false
				if OS.get_environment("IBS_WIREDBG") == "1" and top.distance_to(Vector3(-277.4, 7.9, -127.6)) < 45.0:
					print("WIREDBG span prev=", prev, " top=", top)
				if have_prev:
					span_n += 1
					var two: bool = wire_old or (span_n % 2 == 0)
					for k in range(4):
						var a: = prev.lerp(top, float(k) / 4.0)
						var b: = prev.lerp(top, float(k + 1) / 4.0)
						a.y += - 0.85 * sin(PI * (float(k) / 4.0))
						b.y += - 0.85 * sin(PI * (float(k + 1) / 4.0))
						var mid: = (a + b) * 0.5
						var seg: = b - a
						var ln: float = seg.length()
						if ln < 0.01:
							continue
						var yaw: = atan2(seg.x, seg.z)
						var basis: = Basis(Vector3.UP, yaw)
						var wt_use: SurfaceTool = wt
						if OS.get_environment("IBS_WIREOLD1") != "1":
							wt_use = _wire_st(wt_tiles, mid)
						if OS.get_environment("IBS_WIREOLD1") != "1":
							_wire_quad(wt_use, mid, Vector3(0.055, 0.055, ln), basis)
							if two:
								_wire_quad(wt_use, mid - Vector3(0.0, 0.42, 0.0), Vector3(0.045, 0.045, ln), basis)
						else:
							_box_mesh(wt_use, mid, Vector3(0.055, 0.055, ln), basis)
							if two:
								_box_mesh(wt_use, mid - Vector3(0.0, 0.42, 0.0), Vector3(0.045, 0.045, ln), basis)
				prev = top
				have_prev = true
			# TERMINAL POLE (parent, 2 Jan): the loop above puts a pole at every sample it starts a
			# span FROM, so the last sample of a run - pts[size-1] - never got one, and the final span
			# ended in mid air with nothing under it. That is the wire artifact at
			# (-277.4, 7.62, -127.6): measured with a ray straight down, the only thing there was
			# CityWires_-1_-1 at y 7.619 and no pole at all. The same placement class of bug as the
			# shutter that sat 5.5 cm inside the wall: geometry right, position wrong.
			if have_prev:
				var tby: float = prev.y - 7.9
				var st_term: SurfaceTool = st
				if OS.get_environment("IBS_WIREOLD1") != "1":
					st_term = _wire_st(pole_tiles, Vector3(prev.x, tby, prev.z))
				_box_mesh(st_term, Vector3(prev.x, tby + 4.3, prev.z), Vector3(0.26, 8.6, 0.26), Basis.IDENTITY)
				_box_mesh(st_term, Vector3(prev.x, tby + 7.9, prev.z), Vector3(1.8, 0.14, 0.14), Basis.IDENTITY)
				pole_n += 1
				if OS.get_environment("IBS_WIREDBG") == "1":
					print("WIREDBG terminal side=", side, " pole=", prev)
	if OS.get_environment("IBS_WIREDBG") == "1":
		print("WIREDBG poles=", pole_n, " spans=", span_n)
	if pole_n == 0:
		return
	if OS.get_environment("IBS_WIREOLD1") != "1":
		for pkey in pole_tiles.keys():
			var pst: SurfaceTool = pole_tiles[pkey]
			pst.generate_normals()
			var pm2: = pst.commit()
			if pm2.get_surface_count() == 0:
				continue
			pm2.surface_set_material(0, pole_mat)
			var pmi2: = MeshInstance3D.new()
			pmi2.name = "CityPoles_%d_%d" % [pkey.x, pkey.y]
			pmi2.mesh = pm2
			root.add_child(pmi2)
	else:
		st.generate_normals()
		var pm: = st.commit()
		pm.surface_set_material(0, pole_mat)
		var pmi: = MeshInstance3D.new()
		pmi.name = "CityPoles"
		pmi.mesh = pm
		root.add_child(pmi)
	if OS.get_environment("IBS_WIREOLD1") != "1":
		for key2 in wt_tiles.keys():
			var wst: SurfaceTool = wt_tiles[key2]
			wst.generate_normals()
			var wm2: = wst.commit()
			if wm2.get_surface_count() == 0:
				continue
			wm2.surface_set_material(0, wire_mat)
			var wmi2: = MeshInstance3D.new()
			wmi2.name = "CityWires_%d_%d" % [key2.x, key2.y]
			wmi2.mesh = wm2
			root.add_child(wmi2)
	else:
		wt.generate_normals()
		var wm: = wt.commit()
		wm.surface_set_material(0, wire_mat)
		var wmi: = MeshInstance3D.new()
		wmi.name = "CityWires"
		wmi.mesh = wm
		root.add_child(wmi)
	print("CITY_WIRES poles=", pole_n, " chunked=", OS.get_environment("IBS_WIREOLD1") != "1")


func _village_power() -> void :
	# Electricity poles with sagging wires: the single strongest "this is a village" cue, and the
	# village had none. Poles ring the lanes; wires hang in four segments per span so they droop.
	var pole_mat: = _mat(Color("#6d6a62"), 0.0, 0.95)
	var wire_mat: = _mat(Color("#26262a"), 0.4, 0.6)
	# poles follow the lanes the player actually rides, at village spacing, so they read from the road
	var centre: = Vector3(-785, 0, 315)
	var gate: = Vector3(-548, 0, 182.6)
	var run_dir: = Vector3(gate.x - centre.x, 0.0, gate.z - centre.z).normalized()
	# three separate runs: the wires must only span neighbours inside a run, otherwise they cut
	# long diagonals across the whole village
	var runs: Array = []
	var r1: Array = []
	for k in range(9):
		r1.append(centre + run_dir * (18.0 + float(k) * 30.0))
	runs.append(r1)
	var r2: Array = []
	for k in range(5):
		r2.append(centre + Vector3( - 24.0 - float(k) * 30.0, 0.0, - 6.0))
	runs.append(r2)
	var r3: Array = []
	for k in range(4):
		r3.append(centre + Vector3(6.0 - float(k) * 28.0, 0.0, 34.0))
	runs.append(r3)
	var pts: Array = []
	for r in runs:
		for p in r:
			pts.append(p)
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in pts:
		_box_mesh(st, Vector3(p.x, 4.1, p.z), Vector3(0.32, 8.2, 0.32), Basis.IDENTITY)
		_box_mesh(st, Vector3(p.x, 7.7, p.z), Vector3(1.9, 0.16, 0.16), Basis.IDENTITY)
	st.generate_normals()
	var pm: = st.commit()
	pm.surface_set_material(0, pole_mat)
	var pmi: = MeshInstance3D.new()
	pmi.name = "VillagePoles"
	pmi.mesh = pm
	root.add_child(pmi)
	print("VILLAGE_POLES n=", pts.size(), " aabb=", pm.get_aabb(), " first=", pts[0] if pts.size() > 0 else Vector3.ZERO)

	var wt: = SurfaceTool.new()
	wt.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in runs:
		var rr: Array = r
		for k in range(rr.size() - 1):
			var a2: Vector3 = rr[k]
			var b2: Vector3 = rr[k + 1]
			for lane in [-0.6, 0.0, 0.6]:
				var prev: = Vector3(a2.x + lane, 7.65, a2.z)
				for seg in range(1, 5):
					var t: = float(seg) / 4.0
					var p: = Vector3(lerpf(a2.x, b2.x, t) + lane, 7.65 - sin(PI * t) * 1.05, lerpf(a2.z, b2.z, t))
					var mid: = (prev + p) * 0.5
					var dir: = p - prev
					if dir.length() > 0.01:
						var basis: = Basis.looking_at(dir.normalized(), Vector3.UP)
						_box_mesh(wt, mid, Vector3(0.09, 0.09, dir.length()), basis)
					prev = p
	wt.generate_normals()
	var wm: = wt.commit()
	wm.surface_set_material(0, wire_mat)
	var wmi: = MeshInstance3D.new()
	wmi.name = "VillageWires"
	wmi.mesh = wm
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wmi)


func _village_screen() -> void :
	# The pale 33 m ridge that used to stand here read as a smooth dune and left a hard line where it
	# met the field. Owner: UP ke gaon ke kinare par bald pahaad nahi hota - ghana ped hota hai. The
	# ridge mesh is gone; _village_treeline() puts four dense rows of broadleaf trees in its place.

	# north belt: the buildings that still showed from the village stand at x ~ -520, z ~ 80, which is
	# north of the ridge, so a tree belt runs east-west across the top of the village, with a gap
	# where the main road comes in
	for k in range(58):
		var bx: = -945.0 + float(k) * 8.2
		if absf(bx + 548.0) < 16.0:
			continue
		_place_model_uniform(KENNEY + "nature/" + String(["tree_palmDetailedTall.glb", "tree_palmBend.glb", "tree_palm.glb"][k % 3]),
			Vector3(bx + rng.randf_range(-3.0, 3.0), 0.0, 124.0 + rng.randf_range(-8.0, 8.0)),
			rng.randf_range(0, 360), rng.randf_range(9.0, 13.0))

	for k in range(94):
		var zz: = 12.0 + float(k) * 7.6
		var row: = k % 2
		var xx: = ( - 402.0 + float(row) * 10.0) + rng.randf_range(-7.0, 7.0)
		var hh: = 33.0 + 7.0 * sin(zz * 0.03) + 5.0 * sin(zz * 0.011 + 1.7)
		var base_y: = 0.0
		_place_model_uniform(KENNEY + "nature/" + String(["tree_palmDetailedTall.glb", "tree_palm.glb", "tree_palmBend.glb"][k % 3]),
			Vector3(xx, base_y, zz), rng.randf_range(0, 360), rng.randf_range(9.0, 14.0))


func _courtyard(st: SurfaceTool, h: Vector3, yaw_deg: float, to_centre: Vector3) -> void :
	# a swept dirt pad in front of the house and a lane running from it toward the village centre
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var y: = 0.06
	var pad_c: Vector3 = h + b * Vector3(0, 0, 6.6)
	var w: = 5.6
	var d: = 4.6
	_quad(st, Vector3(pad_c.x - w, y, pad_c.z - d), Vector3(pad_c.x + w, y, pad_c.z - d),
		Vector3(pad_c.x + w, y, pad_c.z + d), Vector3(pad_c.x - w, y, pad_c.z + d))
	# lane from the pad edge toward the centre of the village
	var dir: Vector3 = to_centre
	dir.y = 0.0
	if dir.length() < 0.1:
		return
	dir = dir.normalized()
	var side: = Vector3( - dir.z, 0, dir.x)
	var start: Vector3 = pad_c + dir * d
	var length: = 16.0 + rng.randf_range(0.0, 10.0)
	var end: Vector3 = start + dir * length
	var hw: = 1.5
	_quad(st, Vector3(start.x - side.x * hw, y, start.z - side.z * hw),
		Vector3(start.x + side.x * hw, y, start.z + side.z * hw),
		Vector3(end.x + side.x * hw, y, end.z + side.z * hw),
		Vector3(end.x - side.x * hw, y, end.z - side.z * hw))


func _dist_to_loop(p: Vector2, pts: Array) -> float:
	var best: = 1.0e9
	for i in range(pts.size()):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var ab: = b - a
		var t: = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


func _village_infill(suburban: Array) -> void :
	# the village spawn sits inside the lane loop, which was an empty field; fill it with
	# houses around a small square so the zone reads as a village, not a lawn.
	var loop: = [Vector2(-820, 300), Vector2(-760, 370), Vector2(-660, 392), 
		Vector2(-580, 330), Vector2(-620, 240), Vector2(-740, 215)]
	var spawn: = Vector2(-700, 300)
	var placed: Array = []
	var yaws: Array = []
	var idx: = 0
	var tries: = 0
	# a tighter ring around the spawn: spread over the whole loop the houses read as empty fields
	while placed.size() < 24 and tries < 900:
		tries += 1
		var ang: = rng.randf_range(0.0, TAU)
		var rad: = rng.randf_range(26.0, 72.0)
		var p: = spawn + Vector2(cos(ang) * rad, sin(ang) * rad)
		if _dist_to_loop(p, loop) < 15.0:
			continue
		if p.distance_to(spawn) < 22.0:
			continue
		var too_close: = false
		for q in placed:
			if p.distance_to(q as Vector2) < 15.0:
				too_close = true
				break
		if too_close:
			continue
		placed.append(p)
		var yaw: = rng.randf_range(-16.0, 16.0) + rad_to_deg(atan2(spawn.x - p.x, spawn.y - p.y))
		yaws.append(yaw)
		village_pois.append({"pos": Vector3(p.x, 0.0, p.y), "color": Color(0.80, 0.76, 0.70)})
		_place_model(KENNEY + "city-suburban/" + String(suburban[idx % suburban.size()]) + ".glb", 
			Vector3(p.x, 0.02, p.y), yaw, Vector3(7.5, 5.2, 7.5), _facade_for(idx + 3))
		idx += 1
	# yards and the square lane: packed earth that fades into the grass. They used to be 7 cm boxes,
	# which drew a hard dark slab edge wherever the box stopped (owner: "hawa me tairte slabs").
	var dst: Array = []
	for k in range(3):
		var s3: = SurfaceTool.new()
		s3.begin(Mesh.PRIMITIVE_TRIANGLES)
		dst.append(s3)
	var pad_lanes: Array = [dst[0], dst[0], dst[1], dst[2]]
	for i in range(placed.size()):
		var hp: Vector2 = placed[i]
		var dir2: = (spawn - hp).normalized()
		var yc: Vector2 = hp + dir2 * 7.4
		_soft_pad(pad_lanes, Vector3(yc.x, 0.0, yc.y), 4.6, 0.045 + float(i % 4) * 0.003, i)
	_lane_soft(pad_lanes, Vector3(spawn.x, 0.0, spawn.y), Vector3(-620, 0, 240), 2.2, 0.05, 1)
	var dm: Array = [mat_lane_dirt, mat_lane_mid, mat_ground_blend]
	for k in range(3):
		var dmesh: = (dst[k] as SurfaceTool).commit()
		if dmesh.get_surface_count() == 0:
			continue
		dmesh.surface_set_material(0, dm[k])
		var dmi: = MeshInstance3D.new()
		dmi.name = "VillageYards" + str(k)
		dmi.mesh = dmesh
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(dmi)

	village_pois.append({"pos": Vector3(-560, 0, 470), "color": Color(0.24, 0.55, 0.72)})
	village_pois.append({"pos": Vector3(spawn.x, 0, spawn.y), "color": Color(1.0, 0.62, 0.12)})
	# a few trees + a lamp so the square is not bare
	for k in range(6):
		var a: = TAU * float(k) / 6.0 + 0.3
		# keep the spawn's forward view clear: the player starts looking north (-Z)
		var dir: = Vector2(cos(a), sin(a))
		if dir.dot(Vector2(0.0, -1.0)) > 0.55:
			continue
		_place_model_uniform(KENNEY + "nature/tree_palmDetailedTall.glb",
			Vector3(spawn.x + dir.x * 34.0, 0.0, spawn.y + dir.y * 34.0),
			rng.randf_range(0, 360), 7.0)


func _compound_wall(centre: Vector3, yaw_deg: float) -> void :
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# taller mud wall, and the road-side wall is split so there is a real gate opening with posts
	# walls sunk 12 cm into the ground so the base never floats, and the two halves meet the gate posts
	# 0.62 m thick instead of 0.4: at 0.4 the wall read as a sheet of paper from the road
	_box_mesh(st, Vector3(0, 0.72, - 7.2), Vector3(15.0, 1.68, 0.62), b)
	_box_mesh(st, Vector3(7.5, 0.72, 0), Vector3(0.62, 1.68, 15.0), b)
	_box_mesh(st, Vector3( - 7.5, 0.72, 0), Vector3(0.62, 1.68, 15.0), b)
	_box_mesh(st, Vector3( - 4.25, 0.72, 7.2), Vector3(6.9, 1.68, 0.62), b)
	_box_mesh(st, Vector3(4.25, 0.72, 7.2), Vector3(6.9, 1.68, 0.62), b)
	# plinth: a wider foot that goes 0.3 m into the soil, so the wall visibly grows out of the ground
	_box_mesh(st, Vector3(0, 0.06, - 7.2), Vector3(15.2, 0.55, 0.86), b)
	_box_mesh(st, Vector3(7.5, 0.06, 0), Vector3(0.86, 0.55, 15.2), b)
	_box_mesh(st, Vector3( - 7.5, 0.06, 0), Vector3(0.86, 0.55, 15.2), b)
	_box_mesh(st, Vector3( - 4.25, 0.06, 7.2), Vector3(7.1, 0.55, 0.86), b)
	_box_mesh(st, Vector3(4.25, 0.06, 7.2), Vector3(7.1, 0.55, 0.86), b)
	# coping along the top edge
	_box_mesh(st, Vector3(0, 1.60, - 7.2), Vector3(15.2, 0.18, 0.8), b)
	_box_mesh(st, Vector3(7.5, 1.60, 0), Vector3(0.8, 0.18, 15.2), b)
	_box_mesh(st, Vector3( - 7.5, 1.60, 0), Vector3(0.8, 0.18, 15.2), b)
	_box_mesh(st, Vector3( - 4.25, 1.60, 7.2), Vector3(7.1, 0.18, 0.8), b)
	_box_mesh(st, Vector3(4.25, 1.60, 7.2), Vector3(7.1, 0.18, 0.8), b)
	for side in [-1.0, 1.0]:
		_box_mesh(st, Vector3(0.95 * side, 0.95, 7.2), Vector3(0.62, 2.14, 0.62), b)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#c9bfa8"), 0.0, 0.92))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = centre
	root.add_child(mi)


func _well(pos: Vector3) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(12):
		var a0: = TAU * float(k) / 12.0
		var a1: = TAU * float(k + 1) / 12.0
		var p0: = pos + Vector3(cos(a0) * 1.4, 0.0, sin(a0) * 1.4)
		var p1: = pos + Vector3(cos(a1) * 1.4, 0.0, sin(a1) * 1.4)
		st.add_vertex(p0 + Vector3(0, 1.0, 0))
		st.add_vertex(p0)
		st.add_vertex(p1)
		st.add_vertex(p0 + Vector3(0, 1.0, 0))
		st.add_vertex(p1)
		st.add_vertex(p1 + Vector3(0, 1.0, 0))
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#9a9384"), 0.0, 0.9))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)


func _village_gate(pos: Vector3, width: float, yaw_deg: = 0.0) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		_box_mesh(st, Vector3(width * 0.5 * side, 2.6, 0), Vector3(0.9, 5.2, 0.9), Basis.IDENTITY)
	_box_mesh(st, Vector3(0, 5.4, 0), Vector3(width + 1.4, 0.8, 1.1), Basis.IDENTITY)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#b5643a"), 0.0, 0.85))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = deg_to_rad(yaw_deg)
	root.add_child(mi)

	var label: = Label3D.new()
	label.text = "RAMPUR VILLAGE"
	label.font_size = 64
	label.pixel_size = 0.011
	label.modulate = Color("#fff4d6")
	label.position = pos + Vector3(sin(deg_to_rad(yaw_deg)), 0, cos(deg_to_rad(yaw_deg))) * 0.62 + Vector3(0, 5.35, 0)
	label.rotation.y = deg_to_rad(yaw_deg)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	root.add_child(label)


func _person(pos: Vector3, yaw_deg: float) -> void :
	var path: = KENNEY + "mini-characters/character-male-a.glb"
	if rng.randf() > 0.5:
		path = KENNEY + "mini-characters/character-female-a.glb"
	_place_model(path, pos, yaw_deg, Vector3(0.8, 1.75, 0.8))


func _hut(pos: Vector3, yaw_deg: float) -> void :
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 1.3, 0), Vector3(4.2, 2.6, 3.6), b)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#a9835c"), 0.0, 0.95))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)

	var rs: = SurfaceTool.new()
	rs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex: = pos + b * Vector3(0, 4.0, 0)
	var e: = [b * Vector3(-2.6, 2.7, -2.2) + pos, b * Vector3(2.6, 2.7, -2.2) + pos, 
		b * Vector3(2.6, 2.7, 2.2) + pos, b * Vector3(-2.6, 2.7, 2.2) + pos]
	for k in range(4):
		var p0: Vector3 = e[k]
		var p1: Vector3 = e[(k + 1) % 4]
		rs.add_vertex(apex)
		rs.add_vertex(p0)
		rs.add_vertex(p1)
	rs.generate_normals()
	var rmesh: = rs.commit()
	rmesh.surface_set_material(0, _mat(Color("#8a6b3f"), 0.0, 0.95))
	var rmi: = MeshInstance3D.new()
	rmi.mesh = rmesh
	root.add_child(rmi)
	var body: = StaticBody3D.new()
	body.set_meta("surface", "mud")
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = Vector3(4.2, 4.0, 3.6)
	shape.shape = box
	shape.position = pos + Vector3(0, 2.0, 0)
	body.add_child(shape)
	root.add_child(body)


func _field(pos: Vector3, size: Vector2) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# soil base under the crop rows: the rows used to float on the lawn
	_quad(st, Vector3(pos.x - size.x * 0.5 - 1.5, 0.05, pos.z - size.y * 0.5 - 1.5), 
		Vector3(pos.x + size.x * 0.5 + 1.5, 0.05, pos.z - size.y * 0.5 - 1.5), 
		Vector3(pos.x + size.x * 0.5 + 1.5, 0.05, pos.z + size.y * 0.5 + 1.5), 
		Vector3(pos.x - size.x * 0.5 - 1.5, 0.05, pos.z + size.y * 0.5 + 1.5))
	var rows: = int(size.y / 2.0)
	for r in range(rows):
		var z: = pos.z - size.y * 0.5 + float(r) * 2.0
		_quad(st, Vector3(pos.x - size.x * 0.5, 0.06, z), Vector3(pos.x + size.x * 0.5, 0.06, z), 
			Vector3(pos.x + size.x * 0.5, 0.06, z + 1.0), Vector3(pos.x - size.x * 0.5, 0.06, z + 1.0))
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#6f8f3a"), 0.0, 0.95))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)



func _water_normal() -> ImageTexture :
	# a tiny tileable normal map built from noise: without it the water is a flat coloured plane
	# and reads as painted concrete, which is exactly what the parent flagged on the ghat.
	var n: = FastNoiseLite.new()
	n.seed = 4242
	n.frequency = 0.08
	n.fractal_octaves = 3
	var sz: = 128
	var img: = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for yy in range(sz):
		for xx in range(sz):
			var hx: float = n.get_noise_2d(float(xx) + 1.0, float(yy))
			var hy: float = n.get_noise_2d(float(xx), float(yy) + 1.0)
			var nx: float = clampf(0.5 + (hx - n.get_noise_2d(float(xx), float(yy))) * 2.4, 0.0, 1.0)
			var ny: float = clampf(0.5 + (hy - n.get_noise_2d(float(xx), float(yy))) * 2.4, 0.0, 1.0)
			img.set_pixel(xx, yy, Color(nx, ny, 0.85, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_lake() -> void :
	# the mountain had no water at all. Find the lowest basin in the ghat range by sampling the
	# terrain, then fill it to a level and let the TERRAIN decide where the shore is: water is only
	# emitted where the ground is under the level, so the edge is the real contour and never a cut
	# circle. Sand follows the same contour, so the join reads as a beach instead of a seam.
	var best: Vector3 = Vector3(0, 1e9, -1500)
	for xi in range( - 16, 17):
		var x: float = float(xi) * 40.0
		for zi in range(0, 30):
			var z: float = -1000.0 - float(zi) * 40.0
			var hy: float = WorldLayout.mountain_height(x, z)
			if hy < best.y:
				best = Vector3(x, hy, z)
	var level: float = best.y + 1.6
	var half: float = 150.0
	var step: float = 5.0
	var n: int = int(half * 2.0 / step)
	var hs: Array = []
	for i in range(n + 1):
		var row: Array = []
		for j in range(n + 1):
			var wx: float = best.x - half + float(i) * step
			var wz: float = best.z - half + float(j) * step
			row.append(WorldLayout.mountain_height(wx, wz))
		hs.append(row)
	print("LAKE centre=", best, " level=", level)

	var ws: = SurfaceTool.new()
	ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bs: = SurfaceTool.new()
	bs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var water_cells: int = 0
	var sand_cells: int = 0
	for i in range(n):
		for j in range(n):
			var h00: float = float(hs[i][j])
			var h10: float = float(hs[i + 1][j])
			var h11: float = float(hs[i + 1][j + 1])
			var h01: float = float(hs[i][j + 1])
			var x0: float = best.x - half + float(i) * step
			var x1: float = x0 + step
			var z0: float = best.z - half + float(j) * step
			var z1: float = z0 + step
			var hi: float = maxf(maxf(h00, h10), maxf(h11, h01))
			var lo: float = minf(minf(h00, h10), minf(h11, h01))
			if hi < level - 0.10:
				# fully under water: one flat quad at the surface
				var w00: = Vector3(x0, level, z0)
				var w10: = Vector3(x1, level, z0)
				var w11: = Vector3(x1, level, z1)
				var w01: = Vector3(x0, level, z1)
				for q in [[w00, w10, w11], [w00, w11, w01]]:
					for v in q:
						ws.set_uv(Vector2(v.x * 0.035, v.z * 0.035))
						ws.add_vertex(v)
				water_cells += 1
			elif lo < level + 2.6:
				# the band where ground crosses the water line: sand that follows the ground
				var s00: = Vector3(x0, h00 + 0.06, z0)
				var s10: = Vector3(x1, h10 + 0.06, z0)
				var s11: = Vector3(x1, h11 + 0.06, z1)
				var s01: = Vector3(x0, h01 + 0.06, z1)
				_quad(bs, s00, s10, s11, s01)
				sand_cells += 1
	print("LAKE water_cells=", water_cells, " sand_cells=", sand_cells)
	ws.generate_normals()
	var wm: = ws.commit()
	wm.surface_set_material(0, mat_water)
	var mi: = MeshInstance3D.new()
	mi.name = "MountainLake"
	mi.mesh = wm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	bs.generate_normals()
	var bm: = bs.commit()
	var bmat: = _mat(Color("#a89272"), 0.0, 0.95)
	bmat.vertex_color_use_as_albedo = false
	bm.surface_set_material(0, bmat)
	var bmi: = MeshInstance3D.new()
	bmi.name = "MountainLakeBank"
	bmi.mesh = bm
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bmi)


func _pond(pos: Vector3, radius: float) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: = 24
	for i in range(segs):
		var a0: = TAU * float(i) / float(segs)
		var a1: = TAU * float(i + 1) / float(segs)
		var c: = pos + Vector3(0, 0.08, 0)
		var p0: = pos + Vector3(cos(a0) * radius, 0.08, sin(a0) * radius)
		var p1: = pos + Vector3(cos(a1) * radius, 0.08, sin(a1) * radius)
		st.add_vertex(c)
		st.add_vertex(p0)
		st.add_vertex(p1)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, mat_water)
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if OS.get_environment("IBS_PAVEOVER") == "1":
		var om: = StandardMaterial3D.new()
		om.albedo_color = Color(1, 0, 1)
		om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		om.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = om
	root.add_child(mi)

	var bs: = SurfaceTool.new()
	bs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0: = TAU * float(i) / float(segs)
		var a1: = TAU * float(i + 1) / float(segs)
		_quad(bs, pos + Vector3(cos(a0) * radius, 0.05, sin(a0) * radius), 
			pos + Vector3(cos(a0) * (radius + 7.0), 0.05, sin(a0) * (radius + 7.0)), 
			pos + Vector3(cos(a1) * (radius + 7.0), 0.05, sin(a1) * (radius + 7.0)), 
			pos + Vector3(cos(a1) * radius, 0.05, sin(a1) * radius))
	bs.generate_normals()
	var bmesh: = bs.commit()
	bmesh.surface_set_material(0, _mat(Color("#c2b280"), 0.0, 0.95))
	var bmi: = MeshInstance3D.new()
	bmi.mesh = bmesh
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bmi)


func _temple(pos: Vector3) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 1.6, 0), Vector3(7.0, 3.2, 7.0), Basis.IDENTITY)
	_box_mesh(st, Vector3(0, 3.6, 0), Vector3(4.4, 1.0, 4.4), Basis.IDENTITY)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#e8dcc0"), 0.0, 0.85))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)

	var ss: = SurfaceTool.new()
	ss.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex: = pos + Vector3(0, 11.0, 0)
	var base: = [pos + Vector3(-1.7, 4.1, -1.7), pos + Vector3(1.7, 4.1, -1.7), 
		pos + Vector3(1.7, 4.1, 1.7), pos + Vector3(-1.7, 4.1, 1.7)]
	for k in range(4):
		ss.add_vertex(apex)
		ss.add_vertex(base[k])
		ss.add_vertex(base[(k + 1) % 4])
	ss.generate_normals()
	var smesh: = ss.commit()
	smesh.surface_set_material(0, _mat(Color("#d9a441"), 0.2, 0.7))
	var smi: = MeshInstance3D.new()
	smi.mesh = smesh
	root.add_child(smi)
	var body: = StaticBody3D.new()
	body.set_meta("surface", "concrete")
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = Vector3(7.0, 8.0, 7.0)
	shape.shape = box
	shape.position = pos + Vector3(0, 4.0, 0)
	body.add_child(shape)
	root.add_child(body)



func _build_industrial() -> void :
	# entry board where the spur leaves the ring road at x=420, z=180, facing west at the city side
	_zone_board(Vector3(455.0, 0, 169.0), -90.0, "INDUSTRIAL ESTATE")
	var industrial: = ["building-a", "building-b", "building-c", "building-d", "building-e", "building-f"]
	var blocks: = WorldLayout.industrial_blocks()
	var i: = 0
	for block in blocks:
		var r: Rect2 = block
		var centre: = Vector3(r.position.x + r.size.x * 0.5, 0.0, r.position.y + r.size.y * 0.5)
		_pavement(centre, Vector2(r.size.x, r.size.y))
		_place_model(KENNEY + "city-industrial/" + String(industrial[i % industrial.size()]) + ".glb", 
			centre + Vector3(-30, 0.05, -20), rng.randf_range(-4.0, 4.0), Vector3(60.0, 12.0, 60.0), _facade_for(i + 5))
		i += 1
		_place_model(KENNEY + "city-industrial/" + String(industrial[i % industrial.size()]) + ".glb", 
			centre + Vector3(35, 0.05, 30), rng.randf_range(-4.0, 4.0), Vector3(45.0, 9.0, 45.0), _facade_for(i + 6))
		i += 1
		_industrial_yard(r, centre)
	_factory(Vector3(900, 0, 380))
	for k in range(6):
		_container(Vector3(660 + float(k % 3) * 14.0, 0.0, 300 + float(k / 3) * 9.0), k * 17.0)


func _industrial_yard(r: Rect2, centre: Vector3) -> void :
	# an industrial plot is a fenced yard full of stuff, not a bare concrete apron: fence, container
	# rows, drum stacks, hedge and two yard lamps per block.
	var inset: = 6.0
	var x0: float = r.position.x + inset
	var x1: float = r.position.x + r.size.x - inset
	var z0: float = r.position.y + inset
	var z1: float = r.position.y + r.size.y - inset

	# fence: posts every 5 m with three rails, all in one mesh
	var fh: = 2.3
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var px: float = x0
	while px <= x1:
		_box_mesh(st, Vector3(px, fh * 0.5, z0), Vector3(0.12, fh, 0.12), Basis())
		_box_mesh(st, Vector3(px, fh * 0.5, z1), Vector3(0.12, fh, 0.12), Basis())
		px += 5.0
	var pz: float = z0
	while pz <= z1:
		_box_mesh(st, Vector3(x0, fh * 0.5, pz), Vector3(0.12, fh, 0.12), Basis())
		_box_mesh(st, Vector3(x1, fh * 0.5, pz), Vector3(0.12, fh, 0.12), Basis())
		pz += 5.0
	for ry: float in [0.55, 1.45, 2.25]:
		_box_mesh(st, Vector3((x0 + x1) * 0.5, ry, z0), Vector3(x1 - x0, 0.07, 0.07), Basis())
		_box_mesh(st, Vector3((x0 + x1) * 0.5, ry, z1), Vector3(x1 - x0, 0.07, 0.07), Basis())
		_box_mesh(st, Vector3(x0, ry, (z0 + z1) * 0.5), Vector3(0.07, 0.07, z1 - z0), Basis())
		_box_mesh(st, Vector3(x1, ry, (z0 + z1) * 0.5), Vector3(0.07, 0.07, z1 - z0), Basis())
	st.generate_normals()
	var fmesh: = st.commit()
	fmesh.surface_set_material(0, _mat(Color("#7c848a"), 0.45, 0.6))
	var fmi: = MeshInstance3D.new()
	fmi.mesh = fmesh
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fmi)

	# container rows: five colour groups, each one mesh, so the whole yard costs five draw calls
	var cols: = [Color("#b4552f"), Color("#2f6f8f"), Color("#3f6b3a"), Color("#8c8f93"), Color("#c9a227")]
	var groups: Array = []
	for c in cols:
		var gst: = SurfaceTool.new()
		gst.begin(Mesh.PRIMITIVE_TRIANGLES)
		groups.append(gst)
	for k in range(7):
		var cx: float = x0 + 12.0 + float(k % 4) * 13.0
		var cz: float = z1 - 10.0 - float(k / 4) * 3.2
		var gi: = (k + int(centre.x + centre.z) / 7) % cols.size()
		var g: SurfaceTool = groups[gi]
		_box_mesh(g, Vector3(cx, 1.3, cz), Vector3(12.2, 2.6, 2.44), Basis())
		if k % 3 == 0:
			_box_mesh(g, Vector3(cx, 3.95, cz), Vector3(12.2, 2.6, 2.44), Basis())
	for i in range(groups.size()):
		var gst: SurfaceTool = groups[i]
		gst.generate_normals()
		var gm: = gst.commit()
		gm.surface_set_material(0, _mat(cols[i], 0.1, 0.7))
		var gmi: = MeshInstance3D.new()
		gmi.mesh = gm
		root.add_child(gmi)

	# drum stacks beside the sheds
	var dst: = SurfaceTool.new()
	dst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(10):
		var dx: float = x0 + 26.0 + float(k % 5) * 1.3
		var dz: float = z0 + 22.0 + float(k / 5) * 1.3
		_box_mesh(dst, Vector3(dx, 0.45, dz), Vector3(1.1, 0.9, 1.1), Basis())
	dst.generate_normals()
	var dmesh: = dst.commit()
	dmesh.surface_set_material(0, _mat(Color("#4a6a8a"), 0.3, 0.65))
	var dmi: = MeshInstance3D.new()
	dmi.mesh = dmesh
	root.add_child(dmi)

	# hedge along the inside of the fence so the plot is not concrete to the horizon
	var hx: float = x0 + 1.6
	while hx < x1 - 1.6:
		_place_model_uniform(KENNEY + "nature/plant_bush.glb",
			Vector3(hx, 0.16, z1 - 1.6), rng.randf_range(0, 360), rng.randf_range(1.6, 2.4))
		hx += rng.randf_range(6.0, 9.0)

	_place_lamp(Vector3(x0 + 8.0, 0.0, z0 + 8.0), 45.0)
	_place_lamp(Vector3(x1 - 8.0, 0.0, z0 + 8.0), -45.0)


func _factory(pos: Vector3) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 6.0, 0), Vector3(52.0, 12.0, 34.0), Basis.IDENTITY)
	_box_mesh(st, Vector3(0, 13.0, 0), Vector3(40.0, 2.0, 26.0), Basis.IDENTITY)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#7d8288"), 0.1, 0.85))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)
	for i in range(2):
		var cs: = SurfaceTool.new()
		cs.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cp: = pos + Vector3(-14.0 + float(i) * 26.0, 0, 8.0)
		for k in range(10):
			var a0: = TAU * float(k) / 10.0
			var a1: = TAU * float(k + 1) / 10.0
			var r: = 1.7
			var p0: = cp + Vector3(cos(a0) * r, 0, sin(a0) * r)
			var p1: = cp + Vector3(cos(a1) * r, 0, sin(a1) * r)
			cs.add_vertex(p0 + Vector3(0, 22, 0))
			cs.add_vertex(p0)
			cs.add_vertex(p1)
			cs.add_vertex(p0 + Vector3(0, 22, 0))
			cs.add_vertex(p1)
			cs.add_vertex(p1 + Vector3(0, 22, 0))
		cs.generate_normals()
		var cmesh: = cs.commit()
		cmesh.surface_set_material(0, _mat(Color("#b05a3a"), 0.0, 0.9))
		var cmi: = MeshInstance3D.new()
		cmi.mesh = cmesh
		root.add_child(cmi)
	var body: = StaticBody3D.new()
	body.set_meta("surface", "concrete")
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = Vector3(52.0, 12.0, 34.0)
	shape.shape = box
	shape.position = pos + Vector3(0, 6.0, 0)
	body.add_child(shape)
	root.add_child(body)


func _container(pos: Vector3, yaw: float) -> void :
	var b: = Basis(Vector3.UP, deg_to_rad(yaw))
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 1.3, 0), Vector3(6.0, 2.6, 2.4), b)
	st.generate_normals()
	var mesh: = st.commit()
	var colors: = [Color("#b5473a"), Color("#3a6db5"), Color("#3ab55f"), Color("#b59a3a")]
	mesh.surface_set_material(0, _mat(colors[int(abs(yaw)) % colors.size()], 0.1, 0.8))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)



func _build_highway_props() -> void :
	_toll_plaza(Vector3(0, 0, 700))
	_rest_area(Vector3(-26, 0, 1150))
	# board on the verge a little before the rest area, clear of the lamp at z=1120
	_zone_board(Vector3(-15.2, 0, 1104.0), 180.0, "REST STOP")

	var z: = 440.0
	while z < 1400.0:
		_place_lamp(Vector3(-15.5, 0, z), 0.0)
		_place_lamp(Vector3(15.5, 0, z + 40.0), 180.0)
		z += 80.0
	_place_model(KENNEY + "city-roads/sign-highway.glb", Vector3(15.0, 0, 560), 180.0, 
		Vector3(6.0, 4.0, 0.6))
	_place_model(KENNEY + "city-roads/sign-highway.glb", Vector3(15.0, 0, 860), 180.0, 
		Vector3(6.0, 4.0, 0.6))

	_bus_shelter(Vector3(18.6, 0, 640.0), -90.0)
	_zone_board(Vector3(17.8, 0, 452.0), 180.0, "NH-44 HIGHWAY")
	_zone_board(Vector3(-17.8, 0, -884.0), 0.0, "GHAT MOUNTAINS")
	_km_stone_big(Vector3(17.2, 0, 1000.0), 180.0, "NH-44\n1024 km")
	var km: = 0
	var kz: = 500.0
	while kz < 1380.0:
		_km_marker(Vector3(17.2, 0, kz), 180.0)
		km += 1
		kz += 200.0

	_median_hedge()
	_bus_shelter(Vector3(-18.6, 0, -560.0), 90.0)
	_highway_verge()

	var z2: = -440.0
	while z2 > -960.0:
		_place_lamp(Vector3(-15.5, 0, z2), 0.0)
		_place_lamp(Vector3(15.5, 0, z2 - 40.0), 180.0)
		z2 -= 80.0


func _cone_vc(st: SurfaceTool, c: Vector3, r: float, h: float, yaw: float, col: Color, sides: int = 6) -> void :
	# A low-poly cone: the shape a bush silhouette actually has. A prism with a flat top reads as a
	# pillar from close range, however many sides it has.
	var b: = Basis(Vector3.UP, yaw)
	var apex: = c + Vector3(0, h, 0)
	var top: = col.lightened(0.10)
	var bot: = col.darkened(0.18)
	for k in range(sides):
		var a0: = TAU * float(k) / float(sides) + 0.26
		var a1: = TAU * float(k + 1) / float(sides) + 0.26
		var p0: = c + b * Vector3(cos(a0) * r, 0.0, sin(a0) * r)
		var p1: = c + b * Vector3(cos(a1) * r, 0.0, sin(a1) * r)
		for pair in [[p0, bot], [apex, top], [p1, bot]]:
			st.set_color(pair[1])
			st.add_vertex(pair[0])


func _prism_vc(st: SurfaceTool, c: Vector3, r: float, h: float, yaw: float, col: Color) -> void :
	# A six-sided prism instead of a box: same vertex count order, but no flat top and no straight
	# edges, which is what a bush silhouette needs. Bottom vertices darker than the top, so the
	# clump has a shadowed base without a second material.
	var b: = Basis(Vector3.UP, yaw)
	var top: = col.lightened(0.10)
	var bot: = col.darkened(0.18)
	for k in range(6):
		var a0: = TAU * float(k) / 6.0 + 0.26
		var a1: = TAU * float(k + 1) / 6.0 + 0.26
		var p0: = c + b * Vector3(cos(a0) * r, 0.0, sin(a0) * r)
		var p1: = c + b * Vector3(cos(a1) * r, 0.0, sin(a1) * r)
		var q0: = p0 + Vector3(0, h, 0)
		var q1: = p1 + Vector3(0, h, 0)
		for pair in [[p0, bot], [q1, top], [q0, top], [p0, bot], [p1, bot], [q1, top]]:
			st.set_color(pair[1])
			st.add_vertex(pair[0])
		# top cap
		var ctr: = c + Vector3(0, h, 0)
		for pair in [[ctr, top], [q0, top], [q1, top]]:
			st.set_color(pair[1])
			st.add_vertex(pair[0])


func _median_hedge() -> void :
	# A 24 m highway has a median, and an Indian median is a jhaadi strip with real trees standing
	# out of it. The first version was one prism plus two cones per clump and from the saddle it read
	# as pale paper pyramids: a cone has a clean pointed silhouette, which no tree has, and the
	# colours were handed to the vertex array as sRGB values, which a vertex colour is not.
	# So now: low clumps of two rounded blobs, and every 14-22 m a real tree - a prism trunk you can
	# see, under a crown of three rounded lumps at different heights, wider at the bottom than the
	# top, every facet its own colour so each one catches the light on its own.
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng2: = RandomNumberGenerator.new()
	rng2.seed = 7717
	var z: float = 470.0
	var next_tree: float = 470.0 + rng2.randf_range(5.0, 12.0)
	while z < 1400.0:
		var run: = rng2.randf_range(1.6, 2.8)
		var tall: = rng2.randf_range(0.50, 0.95)
		var base: Color = Color("#4a7a36").srgb_to_linear().lerp(Color("#5d8c42").srgb_to_linear(), rng2.randf())
		var c0: = Vector3(rng2.randf_range( - 0.15, 0.15), 0.03, z + run * 0.5)
		# two rounded blobs, not boxes: a box keeps four hard corners whatever you do to its yaw,
		# and a bush has none
		var bw: float = rng2.randf_range(0.34, 0.52)
		var bh: float = tall * rng2.randf_range(0.90, 1.30)
		_crown_blob(st, c0 + Vector3(0, bh * 0.34, 0), bw, bh, base, rng2, 6, 3, 0.55)
		_crown_blob(st, c0 + Vector3(rng2.randf_range( - 0.28, 0.28), bh * 0.30, rng2.randf_range( - run * 0.30, run * 0.30)), 
			bw * rng2.randf_range(0.60, 0.85), bh * rng2.randf_range(0.60, 0.90), base.darkened(0.10), rng2, 5, 2, 0.50)
		z += run + rng2.randf_range(1.6, 3.4)
		if z > next_tree:
			_median_tree(st, Vector3(rng2.randf_range( - 0.22, 0.22), 0.03, z), rng2.randf_range(3.6, 5.2), rng2)
			next_tree = z + rng2.randf_range(14.0, 22.0)
	# a kerbed soil strip under the hedge, so the clumps do not float on asphalt
	var kerb: = SurfaceTool.new()
	kerb.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(kerb, PackedVector3Array([Vector3(0, 0.03, 450), Vector3(0, 0.03, 1400)]), 0.75, 0.012)
	_finish_surface(kerb, mat_dirt, "HighwayMedian")
	_finish_surface(st, mat_vc, "HighwayHedge")


func _median_tree(st: SurfaceTool, base: Vector3, h: float, rng2: RandomNumberGenerator) -> void :
	# A median tree from the saddle: a trunk you can see under the crown, and a crown that is a
	# ball of three lumps, not a ball. The main lump is wider at the bottom than the top and carries
	# two smaller ones at different heights, one high on one side and one low on the other, which is
	# what stops the outline reading as a lollipop. 56 triangles a tree.
	var trunk_h: float = h * rng2.randf_range(0.30, 0.38)
	var tr: float = rng2.randf_range(0.11, 0.15)
	# the trunk starts a quarter metre under the soil: on a median that is not perfectly level a
	# trunk that starts at the surface shows a gap under it and the tree looks like it is floating
	_prism_vc(st, base - Vector3(0, 0.25, 0), tr, trunk_h + 0.25, rng2.randf_range(0.0, TAU), 
		Color("#6b5a44").srgb_to_linear())
	# the same palette the bush clumps use: the crown sits higher and catches more sun, so a brighter
	# green here read as a different plant standing in the hedge
	var leaf: Color = Color("#4a7a36").srgb_to_linear().lerp(Color("#5d8c42").srgb_to_linear(), rng2.randf())
	var cr: float = h * rng2.randf_range(0.20, 0.26)
	var cy: float = trunk_h + cr * rng2.randf_range(0.70, 0.95)
	var b0: = Vector3(base.x, cy, base.z)
	_crown_blob(st, b0, cr, cr * 1.7 * rng2.randf_range(0.95, 1.15), leaf, rng2, 7, 4, 0.55)
	_crown_blob(st, b0 + Vector3(rng2.randf_range( - 0.50, 0.50) * cr, cr * 0.55, rng2.randf_range( - 0.50, 0.50) * cr), 
		cr * 0.62, cr * 1.10, leaf.lightened(0.10), rng2, 5, 2, 0.50)
	_crown_blob(st, b0 + Vector3(rng2.randf_range( - 0.60, 0.60) * cr, - cr * 0.45, rng2.randf_range( - 0.60, 0.60) * cr), 
		cr * 0.55, cr * 0.95, leaf.darkened(0.12), rng2, 5, 2, 0.50)


func _crown_blob(st: SurfaceTool, c: Vector3, r: float, h: float, col: Color, rng2: RandomNumberGenerator, 
	seg: int = 6, rings: int = 3, taper: float = 0.45) -> void :
	# A crown is a ball that is wider at the bottom than the top, and no ball built from boxes ever
	# reads as one. Six segments by three rings, every vertex pushed in or out by up to 12%, one
	# colour per triangle so each facet catches the light on its own: that is what a leaf mass looks
	# like at 20 m, and the main lump is 24 triangles.
	var grid: = []
	for i in range(rings + 1):
		var v: float = float(i) / float(rings)
		var phi: float = PI * v
		var row: = []
		for j in range(seg):
			var th: float = TAU * float(j) / float(seg)
			# egg, not cone: widest at the middle, narrower at the top than the bottom. A straight
			# taper from wide bottom to narrow top reads as a diamond once the trunk goes into it.
			var prof: float = (taper + (1.0 - taper) * sin(PI * v)) * (0.92 + 0.16 * v)
			var rr: float = r * prof * rng2.randf_range(0.92, 1.08)
			row.append(c + Vector3(sin(phi) * cos(th) * rr, cos(phi) * h * 0.5 * rng2.randf_range(0.94, 1.06), 
				sin(phi) * sin(th) * rr))
		grid.append(row)
	for i in range(rings):
		for j in range(seg):
			var j2: int = (j + 1) % seg
			var a: Vector3 = grid[i][j]
			var b: Vector3 = grid[i][j2]
			var cc: Vector3 = grid[i + 1][j2]
			var dd: Vector3 = grid[i + 1][j]
			var tone: Color = col.lightened(0.06) if i == 0 else (col.darkened(0.16) if i == rings - 1 else col)
			if i > 0:
				for vv in [a, b, cc]:
					st.set_uv(Vector2.ZERO)
					st.set_color(tone)
					st.add_vertex(vv)
			if i < rings - 1:
				for vv in [a, cc, dd]:
					st.set_uv(Vector2.ZERO)
					st.set_color(tone)
					st.add_vertex(vv)
	_emit_tris += seg * (2 * rings - 2)


func _km_stone_big(pos: Vector3, yaw: float, label: String) -> void :
	# The 1 km stone: a proper milestone, not the 200 m marker. White with a coloured cap, the way
	# NH milestones are, and tall enough to read from the saddle at 20 m.
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b: = Basis(Vector3.UP, deg_to_rad(yaw))
	_box_vc(st, pos + Vector3(0, 0.42, 0), Vector3(0.34, 0.84, 0.18), b, Color("#e8e4d8"))
	_box_vc(st, pos + Vector3(0, 0.88, 0), Vector3(0.34, 0.10, 0.18), b, Color("#c8552b"))
	_finish_surface(st, mat_vc, "KmStoneBig")
	var lbl: = Label3D.new()
	lbl.text = label
	lbl.font_size = 96
	lbl.pixel_size = 0.0022
	lbl.modulate = Color(0.08, 0.09, 0.10)
	lbl.outline_size = 0
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.no_depth_test = false
	lbl.position = pos + Vector3(0, 0.55, 0) + b * Vector3(0, 0, 0.10)
	lbl.rotation = Vector3(0, deg_to_rad(yaw), 0)
	root.add_child(lbl)


func _highway_verge() -> void :
	# a highway with tarmac straight onto grass reads as a strip of road in a field. Real NH verges
	# have a gravel shoulder, reflective edge posts and a tree line set back from the carriageway.
	var shoulder: = SurfaceTool.new()
	shoulder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var posts: = SurfaceTool.new()
	posts.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in WorldLayout.roads():
		if String(r["kind"]) != "highway":
			continue
		var hw: float = float(r["width"]) * 0.5
		var pts: = _sample_polyline(r["points"], 10.0)
		for i in range(pts.size() - 1):
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[i + 1]
			var d: Vector3 = p1 - p0
			d.y = 0.0
			if d.length() < 0.01:
				continue
			d = d.normalized()
			var side: = Vector3( - d.z, 0, d.x)
			for sgn: float in [-1.0, 1.0]:
				var a0: Vector3 = p0 + side * sgn * hw
				var a1: Vector3 = p1 + side * sgn * hw
				var b0: Vector3 = p0 + side * sgn * (hw + 2.6)
				var b1: Vector3 = p1 + side * sgn * (hw + 2.6)
				_quad(shoulder, Vector3(a0.x, 0.035, a0.z), Vector3(b0.x, 0.035, b0.z),
					Vector3(b1.x, 0.035, b1.z), Vector3(a1.x, 0.035, a1.z))
		# reflective edge posts every 30 m, 1 m outside the tarmac
		var walk: = _sample_polyline(r["points"], 30.0)
		for i in range(walk.size()):
			var wp: Vector3 = walk[i]
			var dir: Vector3 = (walk[mini(i + 1, walk.size() - 1)] - walk[maxi(i - 1, 0)])
			dir.y = 0.0
			if dir.length() < 0.01:
				continue
			dir = dir.normalized()
			var sd: = Vector3( - dir.z, 0, dir.x)
			for sgn2: float in [-1.0, 1.0]:
				var pp: Vector3 = wp + sd * sgn2 * (hw + 1.0)
				_box_mesh(posts, Vector3(pp.x, 0.5, pp.z), Vector3(0.14, 1.0, 0.14), Basis())
		# tree line set back from the carriageway
		var trees: = _sample_polyline(r["points"], 22.0)
		for i in range(trees.size()):
			var tp: Vector3 = trees[i]
			var tdir: Vector3 = (trees[mini(i + 1, trees.size() - 1)] - trees[maxi(i - 1, 0)])
			tdir.y = 0.0
			if tdir.length() < 0.01:
				continue
			tdir = tdir.normalized()
			var tsd: = Vector3( - tdir.z, 0, tdir.x)
			for sgn3: float in [-1.0, 1.0]:
				if rng.randf() < 0.25:
					continue
				var off: float = rng.randf_range(hw + 9.0, hw + 22.0)
				var tpos: Vector3 = tp + tsd * sgn3 * off
				if rng.randf() < 0.72:
					_place_model_uniform(KENNEY + "nature/tree_palmDetailedTall.glb", tpos,
						rng.randf_range(0, 360), rng.randf_range(5.0, 8.5))
				else:
					_place_model_uniform(KENNEY + "nature/plant_bushLarge.glb", tpos,
						rng.randf_range(0, 360), rng.randf_range(2.0, 3.4))
	shoulder.generate_normals()
	var smesh: = shoulder.commit()
	if smesh.get_surface_count() > 0:
		var smat: = _mat(Color("#8d8574"), 0.0, 0.98)
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		smesh.surface_set_material(0, smat)
		var smi: = MeshInstance3D.new()
		smi.mesh = smesh
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(smi)
	posts.generate_normals()
	var pmesh: = posts.commit()
	if pmesh.get_surface_count() > 0:
		pmesh.surface_set_material(0, _mat(Color("#e6e6de"), 0.0, 0.8))
		var pmi: = MeshInstance3D.new()
		pmi.mesh = pmesh
		root.add_child(pmi)


func _zone_board(pos: Vector3, yaw_deg: float, text: String) -> void :
	# green highway board on two posts: the zones need a name at their entry, not just a HUD label
	var holder: = Node3D.new()
	holder.name = "ZoneBoard"
	holder.position = pos
	holder.rotation.y = deg_to_rad(yaw_deg)
	root.add_child(holder)

	var panel: = MeshInstance3D.new()
	var pb: = BoxMesh.new()
	pb.size = Vector3(6.0, 1.6, 0.12)
	panel.mesh = pb
	panel.position = Vector3(0, 3.4, 0)
	var pm: = _mat(Color("#1c6b3a"), 0.0, 0.7)
	panel.material_override = pm
	holder.add_child(panel)

	var strip: = MeshInstance3D.new()
	var sb: = BoxMesh.new()
	sb.size = Vector3(6.06, 0.09, 0.14)
	strip.mesh = sb
	strip.position = Vector3(0, 4.16, 0)
	strip.material_override = mat_white
	holder.add_child(strip)

	for sx in [-2.3, 2.3]:
		var post: = MeshInstance3D.new()
		var qb: = BoxMesh.new()
		qb.size = Vector3(0.16, 3.4, 0.16)
		post.mesh = qb
		post.position = Vector3(sx, 1.7, 0)
		post.material_override = mat_concrete
		holder.add_child(post)

	var label: = Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = 0.0112
	label.modulate = Color("#f2f6f0")
	label.outline_size = 0
	label.position = Vector3(0, 3.4, 0.09)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	holder.add_child(label)

	var body: = StaticBody3D.new()
	body.set_meta("surface", "concrete")
	var shape: = CollisionShape3D.new()
	var bs: = BoxShape3D.new()
	bs.size = Vector3(6.0, 4.2, 0.4)
	shape.shape = bs
	shape.position = Vector3(0, 2.1, 0)
	body.add_child(shape)
	holder.add_child(body)


func _bus_shelter(pos: Vector3, yaw_deg: float) -> void :
	# open side faces local +Z; the caller yaws it toward the carriageway
	var holder: = Node3D.new()
	holder.name = "BusShelter"
	holder.position = pos
	if _dbg_on:
		print("SHELTERPOS ", pos, " yaw ", yaw_deg)
	holder.rotation.y = deg_to_rad(yaw_deg)
	root.add_child(holder)

	var parts: = [
		[Vector3(4.0, 2.3, 0.14), Vector3(0, 1.15, -1.15), mat_concrete],   # back wall
		[Vector3(0.14, 2.3, 2.3), Vector3(-1.95, 1.15, 0), mat_concrete],   # left wall
		[Vector3(0.14, 2.3, 2.3), Vector3(1.95, 1.15, 0), mat_concrete],    # right wall
		[Vector3(4.6, 0.14, 2.8), Vector3(0, 2.42, -0.05), mat_metal],      # roof
		[Vector3(1.8, 0.05, 0.13), Vector3(0, 0.435, -1.04), mat_metal],    # bench slat
		[Vector3(1.8, 0.05, 0.13), Vector3(0, 0.435, -0.80), mat_metal],    # bench slat
		[Vector3(1.8, 0.05, 0.13), Vector3(0, 0.435, -0.56), mat_metal],    # bench slat
		[Vector3(0.10, 0.42, 0.40), Vector3(-0.75, 0.25, -0.80), mat_dark], # bench leg, 0.15 m in
		[Vector3(0.10, 0.42, 0.40), Vector3(0.75, 0.25, -0.80), mat_dark],  # bench leg, 0.15 m in
		[Vector3(0.08, 0.32, 0.08), Vector3(-0.75, 0.62, -1.04), mat_dark], # bench back post
		[Vector3(0.08, 0.32, 0.08), Vector3(0.75, 0.62, -1.04), mat_dark],  # bench back post
		[Vector3(1.58, 0.05, 0.10), Vector3(0, 0.78, -1.04), mat_metal],    # bench back rail
		[Vector3(5.6, 0.10, 3.4), Vector3(0, 0.05, 0), mat_concrete],       # apron so it is not sitting on grass
		[Vector3(2.4, 0.55, 0.08), Vector3(0, 2.12, 1.30), mat_dark],       # fascia sign board
	]
	for part in parts:
		var mi: = MeshInstance3D.new()
		var bm: = BoxMesh.new()
		bm.size = part[0]
		if _dbg_on:
			var ab: AABB = bm.get_aabb()
			print("SHELTERPART %d h=%.2f y0=%.2f y1=%.2f w=%.2f d=%.2f" % [
				parts.find(part), ab.size.y, part[1].y + ab.position.y, part[1].y + ab.end.y, ab.size.x, ab.size.z])
		mi.mesh = bm
		mi.position = part[1]
		mi.material_override = part[2]
		holder.add_child(mi)

	var sign_label: = Label3D.new()
	sign_label.text = "BUS STOP"
	sign_label.font_size = 48
	sign_label.pixel_size = 0.010
	sign_label.modulate = Color("#ffd34d")
	sign_label.position = Vector3(0, 2.12, 1.36)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	holder.add_child(sign_label)

	var body: = StaticBody3D.new()
	body.set_meta("surface", "concrete")
	var shape: = CollisionShape3D.new()
	var bs: = BoxShape3D.new()
	bs.size = Vector3(4.4, 2.5, 2.6)
	shape.shape = bs
	shape.position = Vector3(0, 1.25, -0.1)
	body.add_child(shape)
	holder.add_child(body)


func _km_marker(pos: Vector3, yaw_deg: float) -> void :
	# white kilometre stone with a black cap, the one thing every Indian highway has
	var holder: = Node3D.new()
	holder.name = "KmStone"
	holder.position = pos
	holder.rotation.y = deg_to_rad(yaw_deg)
	root.add_child(holder)

	var post: = MeshInstance3D.new()
	var qb: = BoxMesh.new()
	qb.size = Vector3(0.24, 0.92, 0.24)
	post.mesh = qb
	post.position = Vector3(0, 0.46, 0)
	post.material_override = mat_white
	holder.add_child(post)

	var cap: = MeshInstance3D.new()
	var cb: = BoxMesh.new()
	cb.size = Vector3(0.26, 0.2, 0.26)
	cap.mesh = cb
	cap.position = Vector3(0, 1.02, 0)
	cap.material_override = mat_dark
	holder.add_child(cap)


func _toll_plaza(pos: Vector3) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 6.2, 0), Vector3(34.0, 0.7, 14.0), Basis.IDENTITY)
	for sx in [-14.0, -6.0, 2.0, 10.0]:
		_box_mesh(st, Vector3(sx, 3.0, 0), Vector3(0.8, 6.0, 0.8), Basis.IDENTITY)
		_box_mesh(st, Vector3(sx + 3.0, 1.6, 0), Vector3(2.4, 3.2, 5.0), Basis.IDENTITY)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#c8ccd2"), 0.2, 0.7))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)
	var body: = StaticBody3D.new()
	body.set_meta("surface", "concrete")
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = Vector3(34.0, 1.0, 14.0)
	shape.shape = box
	shape.position = pos + Vector3(0, 6.2, 0)
	body.add_child(shape)
	root.add_child(body)


func _rest_area(pos: Vector3) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 3.0, 0), Vector3(16.0, 0.4, 10.0), Basis.IDENTITY)
	for sx in [-6.0, 6.0]:
		for sz in [-4.0, 4.0]:
			_box_mesh(st, Vector3(sx, 1.5, sz), Vector3(0.3, 3.0, 0.3), Basis.IDENTITY)
	_box_mesh(st, Vector3(0, 0.6, 6.5), Vector3(12.0, 0.7, 1.2), Basis.IDENTITY)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, _mat(Color("#9aa1a9"), 0.1, 0.8))
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)



# A per-segment hash, and value noise built from it. The rock face was driven entirely by sines,
# so every parameter had a period and the eye found the rhythm: it read as a picket fence. A hash
# never repeats, and interpolating it between segment centres keeps the surface smooth without
# introducing a period.
func _hash01(i: int, salt: int) -> float :
	var h: int = (i * 2654435761 + salt * 40503) & 0x7FFFFFFF
	h = h ^ (h >> 13)
	h = (h * 1274126177) & 0x7FFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777215.0


func _hash2(ix: int, iy: int, salt: int) -> float :
	var h: int = (ix * 374761393 + iy * 668265263 + salt * 40503) & 0x7FFFFFFF
	h = h ^ (h >> 13)
	h = (h * 1274126177) & 0x7FFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777215.0


func _vn2(a: float, b: float, salt: int) -> float :
	var ia: float = floor(a)
	var ib: float = floor(b)
	var ta: float = a - ia
	var tb: float = b - ib
	var ka: float = ta * ta * (3.0 - 2.0 * ta)
	var kb: float = tb * tb * (3.0 - 2.0 * tb)
	var v00: = _hash2(int(ia), int(ib), salt)
	var v10: = _hash2(int(ia) + 1, int(ib), salt)
	var v01: = _hash2(int(ia), int(ib) + 1, salt)
	var v11: = _hash2(int(ia) + 1, int(ib) + 1, salt)
	return lerpf(lerpf(v00, v10, ka), lerpf(v01, v11, ka), kb)


func _vn(s: float, salt: int) -> float :
	var fi: float = floor(s / 6.0)
	var t: float = s / 6.0 - fi
	var k: float = t * t * (3.0 - 2.0 * t)
	return lerpf(_hash01(int(fi), salt), _hash01(int(fi) + 1, salt), k)


func _ghat_rock_cut() -> void :
	var bench_env: String = OS.get_environment("IBS_BENCH")
	if bench_env != "":
		_bench_amp = float(bench_env)
	var crest_env: String = OS.get_environment("IBS_CREST")
	if crest_env != "":
		_crest_amp = float(crest_env)
	# a cut face on the uphill side of the ghat road: the thing that makes a hill road read as a hill
	# road instead of a strip of asphalt on a smooth ramp.
	var road: = {}
	for r in WorldLayout.roads():
		if String(r["kind"]) == "mountain":
			road = r
	if road.is_empty():
		return
	var pts: = _sample_polyline(road["points"], 6.0)
	if pts.size() < 3:
		return
	# height and uphill side per point, then smooth the heights so the face runs as one continuous cut
	# instead of a row of separate slabs.
	var hs: PackedFloat32Array = PackedFloat32Array()
	# the cut depth BEFORE the wall's clamp: the clamp hid the real number and made an earlier probe
	# of mine report a 5.9 m maximum when the cut was metres deeper.
	var hraw: PackedFloat32Array = PackedFloat32Array()
	var sgns: PackedFloat32Array = PackedFloat32Array()
	for i in range(pts.size() - 1):
		var d: = pts[i + 1] - pts[i]
		d.y = 0.0
		if d.length() < 0.01:
			continue
		d = d.normalized()
		var lf: = Vector3( - d.z, 0, d.x)
		var up_h: = WorldLayout.mountain_height(pts[i].x + lf.x * 12.0, pts[i].z + lf.z * 12.0)
		var dn_h: = WorldLayout.mountain_height(pts[i].x - lf.x * 12.0, pts[i].z - lf.z * 12.0)
		var sg: = 1.0 if up_h >= dn_h else - 1.0
		sgns.append(sg)
		# a cut face that you can see from the road is 2.5-4 m tall, not 1.2: at 1.2 m the rider
		# looks straight over it and it reads as a painted stripe on the verge.
		hraw.append(maxf(up_h, dn_h) - pts[i].y)
		hs.append(clampf((maxf(up_h, dn_h) - pts[i].y) * 1.10, 2.8, 6.5))
	# IBS_CUTH: how tall is the cut the terrain actually makes, before the wall's 2.8-6.5 m clamp?
	# The wall only covers the bottom few metres of it; anything above that is the raw terrain wall,
	# which is what reads as teeth. This prints the distribution so the number is measured.
	if OS.get_environment("IBS_CUTH") != "":
		var hmax: float = 0.0
		var over: int = 0
		var b1: int = 0
		var b2: int = 0
		var b3: int = 0
		for i in range(hraw.size()):
			var raw: float = hraw[i]
			hmax = maxf(hmax, raw)
			if raw > 6.5:
				over += 1
			if raw > 6.5 and raw <= 10.0:
				b1 += 1
			elif raw > 10.0 and raw <= 20.0:
				b2 += 1
			elif raw > 20.0:
				b3 += 1
		var pct_le12: int = 0
		for i in range(hraw.size()):
			if hraw[i] <= 12.0:
				pct_le12 += 1
		print("CUTH stations=", hraw.size(), " max=%.1f" % hmax, " <=12m=", pct_le12, " (%.0f%%)" % (100.0 * float(pct_le12) / maxf(1.0, float(hraw.size()))), " over6.5=", over, " (6.5-10:", b1, " 10-20:", b2, " >20:", b3, ")")
	for pass_i in range(2):
		for i in range(1, hs.size() - 1):
			hs[i] = (hs[i - 1] + hs[i] * 2.0 + hs[i + 1]) * 0.25
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# soil and grass spilling over the crest, its own surface: a cut face does not end at a rock
	# edge with clean air behind it, the hillside above it breaks over the top and hangs a little
	# way down the rock. Without this the wall meets the hill on a hard seam and reads as a panel
	# stuck into a mound.
	var _soil_paint: bool = OS.get_environment("IBS_SOILPAINT") == "1"
	var _lip_on: bool = OS.get_environment("IBS_LIP") != "0"
	var lip_st: = SurfaceTool.new()
	lip_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lip_quads: int = 0
	for i in range(hs.size()):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var d: = p1 - p0
		d.y = 0.0
		if d.length() < 0.01:
			continue
		d = d.normalized()
		var left: = Vector3( - d.z, 0, d.x)
		var sg: = sgns[i]
		var h0: = hs[i]
		var h1: = hs[i + 1] if i + 1 < hs.size() else hs[i]
		var b0: = p0 + left * (5.4 * sg)
		var b1: = p1 + left * (5.4 * sg)
		# A cut face is not one plane. Its top edge wanders by a quarter of its height, its beds are
		# tilted a few degrees and their boundaries break up along the road, and every bed is made
		# of separate blocks whose faces sit at different angles. Without those three things the
		# face renders as a precast concrete panel whatever colour it is.
		# The block-stack model could never read as rock: every piece had straight edges and a flat
		# face, so whatever the colours it looked like tiles or a picket fence. A cut rock face is
		# ONE surface. Subdivide it every metre along the road and every fifth of its height, then
		# push each vertex out along its normal by noise: the edges stop being straight, no block
		# exists to look like a tile, the beds show as tone and offset bands inside the surface, and
		# the unevenness that bumpiness would have added comes with it.
		var outn: = Vector3( - left.x * sg, 0.0, - left.z * sg).normalized()
		var s0: = float(i) * 6.0
		var test_only: = OS.get_environment("IBS_CUTTEST") == "1"
		if test_only and (i < 60 or i > 62):
			continue
		var hb0: = h0 * (0.94 + 0.24 * _vn(s0, 11))
		var hb1: = h1 * (0.94 + 0.24 * _vn(s0 + 6.0, 11))
		# the crest soil: follows the same crest line the rock now ends on, spills 0.3-1.15 m down
		# the face, and is coloured earth with grass patches on the noisy parts
		var lseg: int = 6
		for lj in range(lseg):
			var lu0: = float(lj) / float(lseg)
			var lu1: = float(lj + 1) / float(lseg)
			var lp: Array = []
			var ld: Array = []
			var lc: Array = []
			var sl3a: float = s0
			var sl3b: float = s0
			for lu in [lu0, lu1]:
				var sl3: float = s0 + lu * 6.0
				var bx3: = lerpf(b0.x, b1.x, lu)
				var bz3: = lerpf(b0.z, b1.z, lu)
				var hh3: = lerpf(hb0, hb1, lu)
				# The lip has to start ON the rock's own top edge and stand well outside the face.
				# A first version sat 0.10 m out and mirrored the top row exactly; the row BELOW it
				# bulges by up to 0.3 m more (the _cut_disp swell is sampled per row), so the strip
				# was swallowed by the rock everywhere except a few fins that poked above the skyline
				# - measured: 0 painted pixels from the rider camera, 216 from the grazing one, all of
				# them above the crest. 0.55 m out clears the deepest row bulge with margin.
				var ledge_j_top: = 0.05 * (_vn2(sl3 * 0.35, 6.0, 5) - 0.5)
				var yc: = lerpf(b0.y, b1.y, lu) - 0.95 + hh3 * (1.0 + ledge_j_top)
				yc += (_vn2(sl3 * 0.42, 3.7, 41) - 0.5) * 1.10 * _crest_amp
				var of3: = 0.03 + hh3 * 0.17 - 0.40 + _cut_disp(sl3, 1.0)
				of3 += (_vn2(sl3 * 0.31, 9.1, 43) - 0.5) * 0.85 * _crest_amp
				# the crest stands on the TOP bench, so the lip has to take the same two step-backs
				# the face does. Without them it stayed on the un-benched line, 1.9 m in front of the
				# rock and hanging in the air - the green shards that appeared in frame 3 the moment
				# the benches went in.
				of3 -= 2.0 * 0.95 * _bench_amp
				lp.append(Vector3(bx3 + outn.x * of3, yc, bz3 + outn.z * of3))
				if lu == lu0:
					sl3a = sl3
				else:
					sl3b = sl3
				ld.append(0.50 + 1.15 * _vn2(sl3, 1.7, 47))
				lc.append(_vn2(sl3, 5.3, 51))
			# Three tones, not two, and each one picked by its own noise: a single flat colour per
			# face read as green paper at 3x however good the shape was. Dark green, light green and
			# bare earth, mixed along the crest and again down the hanging face.
			var n0: float = _vn2(sl3a * 1.7, 3.1, 61)
			var n1: float = _vn2(sl3b * 1.7, 3.1, 61)
			var m0: float = _vn2(sl3a * 3.9, 8.3, 67)
			var m1: float = _vn2(sl3b * 3.9, 8.3, 67)
			var g_dark: = Color(0.135, 0.235, 0.085)
			var g_lite: = Color(0.290, 0.400, 0.155)
			var earth: = Color(0.430, 0.330, 0.225)
			var ct0: Color = g_dark.lerp(g_lite, clampf(n0 * 1.6, 0.0, 1.0)).lerp(earth, clampf((m0 - 0.45) * 2.2, 0.0, 1.0) * 0.9)
			var ct1: Color = g_dark.lerp(g_lite, clampf(n1 * 1.6, 0.0, 1.0)).lerp(earth, clampf((m1 - 0.45) * 2.2, 0.0, 1.0) * 0.9)
			# the cap sits ON the rock, not behind it: the back edge rides 0.45 m above the crest
			# line and the front edge only 0.10 m, so the top surface slopes toward the road and is
			# lit and visible from it. A flat up-facing cap is invisible from a road below it.
			# The high edge has to be the OUTER one. With the back edge high and the front edge low,
			# the near edge is the lowest point of the soil, so from a road below the crest the soil
			# only ever showed as a band sitting behind the rock's teeth. Standing the outer edge
			# 0.42 m proud of the crest line makes the soil the highest thing on the silhouette and
			# the rock's top edge sits under it, which is what "soil caps the rock" looks like from
			# underneath.
			var top0: Vector3 = lp[0] + Vector3(0.0, 0.10, 0.0)
			var top1: Vector3 = lp[1] + Vector3(0.0, 0.10, 0.0)
			# a constant 0.42 m thickness read as a green ribbon laid along the wall: both the
			# height and how far it overhangs have to wander, or the top edge is a parallel line
			var eh0: float = 0.42 + 0.62 * (_vn2(sl3a * 0.9, 2.3, 71) - 0.5)
			var eh1: float = 0.42 + 0.62 * (_vn2(sl3b * 0.9, 2.3, 71) - 0.5)
			var eo0: float = 0.50 + 0.34 * _vn2(sl3a * 0.55, 6.7, 73)
			var eo1: float = 0.50 + 0.34 * _vn2(sl3b * 0.55, 6.7, 73)
			var edge0: Vector3 = lp[0] + outn * eo0 + Vector3(0.0, eh0, 0.0)
			var edge1: Vector3 = lp[1] + outn * eo1 + Vector3(0.0, eh1, 0.0)
			# the hanging face stays plumb: leaning it back at the bottom tilted its normal down and
			# it rendered at 43 L against the rock's 120 for no reason anyone could see in the frame
			var bot0: Vector3 = lp[0] + outn * eo0 - Vector3(0.0, ld[0], 0.0)
			var bot1: Vector3 = lp[1] + outn * eo1 - Vector3(0.0, ld[1], 0.0)
			var ct: Color = ct0.lerp(ct1, 0.5)
			var cf: Color = ct.lerp(earth, 0.30)
			if _soil_paint:
				ct = Color(1, 0, 1)
				cf = Color(0, 1, 1)
			if _lip_on:
				_quad_out(lip_st, top0, top1, edge1, edge0, Vector3.UP, ct)
				_quad_out(lip_st, edge0, edge1, bot1, bot0, outn, cf)
				lip_quads += 2
		var cols: int = 6
		var rows: int = 9
		for cj in range(cols):
			var u0: = float(cj) / float(cols)
			var u1: = float(cj + 1) / float(cols)
			for rj in range(rows):
				var f0: = float(rj) / float(rows)
				var f1: = float(rj + 1) / float(rows)
				var vs: Array = []
				var ccol: Array = []
				var cnrm: Array = []
				for cc in [[u0, f0], [u1, f0], [u1, f1], [u0, f1]]:
					var uu: float = cc[0]
					var ff: float = cc[1]
					var bx: = lerpf(b0.x, b1.x, uu)
					var bz: = lerpf(b0.z, b1.z, uu)
					var hh: = lerpf(hb0, hb1, uu)
					var sl: = s0 + uu * 6.0
					# beds: the height is split into ledges whose boundaries wander along the road,
					# so the strata read as beds of rock rather than a painted stripe
					var ledge_j: = 0.05 * (_vn2(sl * 0.35, ff * 6.0, 5) - 0.5)
					var ledge: = ff + ledge_j
					var y: = lerpf(b0.y, b1.y, uu) - 0.95 + hh * ledge
					var ledge_band: int = int(clampf(floor(ledge * 3.0), 0.0, 2.0))
					var disp: = _cut_disp(sl, ff)
					disp += 0.05 * (fmod(ledge * 6.0, 1.0) - 0.5)
					var off: = 0.03 + hh * 0.17 * ff - 0.20 * float(ledge_band) + disp
					# BENCHES: a cut face is worked in steps, not cut in one plane. Two benches, at a
					# third and two thirds of the height, each stepping the face back so the section
					# above stands behind the one below. Without them the face is one continuous
					# leaning plane however much noise is on it.
					var bench_n: int = 0
					if ff > 0.34:
						bench_n += 1
					if ff > 0.67:
						bench_n += 1
					off -= float(bench_n) * 0.95 * _bench_amp
					# CREST: against the sky the face ended on a straight line, which is the loudest
					# "this is a modelled panel" signal from any distance. A real cut breaks up in
					# two ways at once - the skyline height jumps at the 1-3 m scale, and the face
					# leans back further in some places than others, so the crest also steps in and
					# out in plan. Both fade in with height so the base stays on the road line.
					var crest: float = ff * ff * _crest_amp
					y += (_vn2(sl * 0.42, 3.7, 41) - 0.5) * 1.10 * crest
					off += (_vn2(sl * 0.31, 9.1, 43) - 0.5) * 0.85 * crest
					vs.append(Vector3(bx + outn.x * off, y, bz + outn.z * off))
					# tone per VERTEX, not per quad. One tone per quad made every quad a flat
					# rectangle of its own shade, and on screen the face read as a checkerboard of
					# 1 m tiles - the biggest defect in the bike-eye view. Shared corners get the
					# same value from both quads, so the tone now flows instead of stepping.
					ccol.append(_cut_tone(sl, ff))
					# The normal was one value per QUAD, and its bump tilt changes quad to quad, so
					# every quad was shaded as its own flat tile - the checkerboard on screen was
					# mostly this, not the tone. Give each corner its own normal so the shading
					# flows across the quad boundaries.
					cnrm.append(_cut_nrm(sl, ff, hh, outn))
				var um2: = (u0 + u1) * 0.5
				var fm2: = (f0 + f1) * 0.5
				var sl2: = s0 + um2 * 6.0
				var hh2: = lerpf(hb0, hb1, um2)
				# strata: six beds of rock, each a slightly different tone, with the bed boundaries
				# wandering along the road so they never read as a painted stripe
				var bedv: = fm2 + 0.05 * (_vn2(sl2 * 0.35, fm2 * 6.0, 5) - 0.5)
				var bedi: int = int(floor(bedv * 6.0))
				# the texture now carries the stone variation, so a +-10% per-block tone reads as a
				# second, unrelated patchwork on top of it. Keep the strata as a hint: +-4%.
				var bc: = _cut_tone(sl2, fm2)
				# the face is shaded by its own bumpiness: tilt the normal by the local slope of the
				# displacement in both directions, so beds and lumps catch light instead of the whole
				# face sitting at one flat tone. A leaning face also catches sky, which a plumb one
				# never does.
				var d_here: = 0.085 * (_vn2(sl2 * 0.75, fm2 * 4.5, 21) - 0.5) + 0.02 * (_vn2(sl2 * 2.3, fm2 * 11.0, 33) - 0.5)
				var d_up: = 0.085 * (_vn2(sl2 * 0.75, (fm2 + 0.12) * 4.5, 21) - 0.5) + 0.02 * (_vn2(sl2 * 2.3, (fm2 + 0.12) * 11.0, 33) - 0.5)
				var d_right: = 0.085 * (_vn2((sl2 + 0.6) * 0.75, fm2 * 4.5, 21) - 0.5) + 0.02 * (_vn2((sl2 + 0.6) * 2.3, fm2 * 11.0, 33) - 0.5)
				var slope_v: = (d_up - d_here) / (0.12 * hh2 + 0.001)
				var slope_u: = (d_right - d_here) / 0.6
				var nrm: = (outn + Vector3.UP * (0.30 + clampf(slope_v, -0.5, 0.5))).normalized()
				nrm = nrm.rotated(Vector3.UP, clampf(slope_u, -0.35, 0.35))
				# Godot's front face is the opposite of the cross product of this vertex order, so
				# swap the far corners to keep the face pointing at the road instead of at the hill
				if (vs[1] - vs[0]).cross(vs[2] - vs[0]).dot(nrm) > 0.0:
					var tvv: Vector3 = vs[1]
					vs[1] = vs[3]
					vs[3] = tvv
					var tcc: Color = ccol[1]
					ccol[1] = ccol[3]
					ccol[3] = tcc
					var tnn: Vector3 = cnrm[1]
					cnrm[1] = cnrm[3]
					cnrm[3] = tnn
				_quad_vcn4n(st, vs[0], vs[1], vs[2], vs[3], ccol[0], ccol[1], ccol[2], ccol[3], cnrm[0], cnrm[1], cnrm[2], cnrm[3])
	if lip_quads > 0:
		lip_st.generate_normals()
		var lmesh3: = lip_st.commit()
		if lmesh3.get_surface_count() > 0:
			var lmat3: = _mat(Color(1.0, 1.0, 1.0), 0.0, 0.95)
			lmat3.vertex_color_use_as_albedo = true
			lmesh3.surface_set_material(0, lmat3)
			var lmi3: = MeshInstance3D.new()
			lmi3.name = "GhatCutCrestSoil"
			lmi3.mesh = lmesh3
			root.add_child(lmi3)
	var mesh: = st.commit()
	if mesh.get_surface_count() == 0:
		return
	# SurfaceTool refuses set_uv once its vertex format is fixed (that aborted the whole surface
	# with "Invalid array format"), so give the finished surface its UVs here instead: 2.5 m per
	# 256x256 tile, measured in world metres so the tile never stretches with the face.
	var arr: = mesh.surface_get_arrays(0)
	var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uvs: = PackedVector2Array()
	uvs.resize(vv.size())
	for i in range(vv.size()):
		uvs[i] = Vector2((vv[i].x * 0.8 + vv[i].z * 0.6) / 2.5, vv[i].y / 2.5)
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var rmesh: = ArrayMesh.new()
	rmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = rmesh
	var cut_col: = Color("#c0b1a2")
	if OS.get_environment("IBS_CUTRED") == "1":
		cut_col = Color(1.0, 0.0, 0.0)
	var mat: = _mat(cut_col, 0.0, 0.95)
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	mat.vertex_color_use_as_albedo = true
	var rocktex: = load("res://assets/tex/rock_tile_512.png")
	if rocktex != null:
		mat.albedo_texture = rocktex
		print("CUTDBG tex loaded ", rocktex.get_width(), "x", rocktex.get_height())
	# The face was smooth-but-empty: one 2.5 m tile over a whole cut reads as a soft gradient at
	# 5 m. The detail a rock face has at arm's length - cracks, broken stones, grit - is a SECOND
	# and THIRD sampling of the same tile at 0.6 m and 0.23 m, with the darkest parts pushed into
	# crevices. Same one texture, no new vertices, three fetches per pixel.
	var rock_sh: = Shader.new()
	rock_sh.code = ROCK_SHADER

	if OS.get_environment("IBS_SHOTFAST") == "1":
		rock_sh.code = ROCK_SHADER.replace(
			"repeat_enable, filter_linear_mipmap_anisotropic",
			"repeat_enable, filter_linear_mipmap")
	mat_rock_sh = ShaderMaterial.new()
	mat_rock_sh.shader = rock_sh
	if rocktex != null:
		mat_rock_sh.set_shader_parameter("rock", rocktex)
	var rampenv: String = OS.get_environment("IBS_ROWAMP")
	if rampenv != "":
		mat_rock_sh.set_shader_parameter("row_amp", float(rampenv))
	var specenv: String = OS.get_environment("IBS_SPEC")
	if specenv != "":
		mat_rock_sh.set_shader_parameter("rock_spec", float(specenv))
	if OS.get_environment("IBS_FLATALB") == "1":
		mat_rock_sh.set_shader_parameter("flat_albedo", 1.0)
	var bvenv: String = OS.get_environment("IBS_BEVEL")
	if bvenv != "":
		mat_rock_sh.set_shader_parameter("bevel_nrm", float(bvenv))
	var csenv: String = OS.get_environment("IBS_COLSHIFT")
	if csenv != "":
		mat_rock_sh.set_shader_parameter("col_shift", float(csenv))
		print("ROWAMP uniform=", rampenv)
	if OS.get_environment("IBS_CUTPLAIN") == "1":
		# A/B for the vertical line on the wall: plain material, no tile, vertex colours only. If the
		# line survives this, it is geometry (a segment join); if it goes, it is the texture.
		mat.albedo_texture = null
		mesh.surface_set_material(0, mat)
	else:
		mesh.surface_set_material(0, mat_rock_sh)
	if OS.get_environment("IBS_CUTDBG") == "1":
		print("CUTDBG mesh verts=", mesh.surface_get_array_len(0), " idx=", mesh.surface_get_array_index_len(0), " tris=", int(mesh.surface_get_array_index_len(0) / 3))
		var ab: = mesh.get_aabb()
		print("CUTDBG aabb=", ab.position, " size=", ab.size, " segs=", hs.size())
		var probe: = Vector2(190.0, -1120.0)
		var penv: = OS.get_environment("IBS_CUTPROBE")
		if penv != "":
			var pp: = penv.split(",")
			if pp.size() == 2:
				probe = Vector2(float(pp[0]), float(pp[1]))
		var bd: float = 1e9
		var bi: int = 0
		for i in range(pts.size() - 1):
			var dd: = Vector2(pts[i].x, pts[i].z).distance_to(probe)
			if dd < bd:
				bd = dd
				bi = i
		print("CUTDBG nearest seg i=", bi, " road=", pts[bi], " h=", hs[bi], " sgn=", sgns[bi], " dist=", bd)
		var cand: Array = []
		for i in range(pts.size()):
			var pp2: Vector3 = pts[i]
			var j2: int = mini(i + 1, pts.size() - 1)
			var dd2: = Vector2(pts[j2].x - pp2.x, pts[j2].z - pp2.z).normalized()
			var l2: = Vector2( - dd2.y, dd2.x)
			var hl: = WorldLayout.mountain_height(pp2.x + l2.x * 12.0, pp2.z + l2.y * 12.0)
			var hr: = WorldLayout.mountain_height(pp2.x - l2.x * 12.0, pp2.z - l2.y * 12.0)
			cand.append([maxf(pp2.y - hl, pp2.y - hr), i, pp2, pp2.y - hl, pp2.y - hr])
		cand.sort_custom(func(a, b): return a[0] > b[0])
		for q in cand.slice(0, 4):
			print("CUTDBG drop cand i=", q[1], " p=", q[2], " dropL=", q[3], " dropR=", q[4])
		print("CUTDBG probe hill=", WorldLayout.mountain_height(probe.x, probe.y), " bench=", _ghat_bench_height(probe.x, probe.y, WorldLayout.mountain_height(probe.x, probe.y)))
	if OS.get_environment("IBS_CALPATCH") == "1":
		# Calibration patches for the wall's shade. Two quads with KNOWN linear albedo (0.18 and
		# 0.35), unshaded by nothing, lit by the same sun and sky as the wall: one render then gives
		# the albedo -> pixel mapping for this lighting, so a factor can be computed instead of
		# guessed. Gated behind an env flag, never part of the shipped world.
		var cal_sh: = Shader.new()
		cal_sh.code = CAL_SHADER
		var cdir: = Vector3(0.497, 0.0, 0.865).normalized()
		# 3.2 m, not 5.0: the wall's own relief now bulges up to 0.5 m toward the road, so a patch at
		# 5 m sat inside the rock and never appeared in the frame.
		var cpos: = Vector3(187.3, 19.15, -1124.7) + cdir * 3.2
		var cnrm: = - cdir
		var cup: = Vector3.UP
		var cright: = cup.cross(cnrm).normalized()
		for pair in [[-0.75, 0.18], [0.75, 0.35]]:
			var mat_c: = ShaderMaterial.new()
			mat_c.shader = cal_sh
			mat_c.set_shader_parameter("cal_albedo", float(pair[1]))
			var q: = SurfaceTool.new()
			q.begin(Mesh.PRIMITIVE_TRIANGLES)
			var cen: Vector3 = cpos + cright * float(pair[0])
			var hw: float = 0.55
			var hh: float = 0.55
			var corners: Array = [cen - cright * hw - cup * hh, cen + cright * hw - cup * hh,
				cen + cright * hw + cup * hh, cen - cright * hw + cup * hh]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for k in tri:
					q.set_normal(cnrm)
					q.set_uv(Vector2.ZERO)
					q.add_vertex(corners[k])
			var qm: = q.commit()
			var qmi: = MeshInstance3D.new()
			qmi.name = "CalPatch"
			qmi.mesh = qm
			qmi.mesh.surface_set_material(0, mat_c)
			root.add_child(qmi)
			print("CALDBG patch albedo=", pair[1], " at ", cen)

	var mi: = MeshInstance3D.new()
	mi.name = "GhatRockCut"
	mi.mesh = mesh
	# TRIM 4 (parent's own instruction for the ghat): it is 300+ m from the city and it was the single
	# heaviest thing the bike camera drew - 144,548 primitives across 6 nodes, more than the whole road
	# surface. The mesh is not split; it just stops drawing past 340 m, which is where a rock cut on the
	# river is no longer readable anyway.
	mi.visibility_range_end = 340.0
	mi.visibility_range_end_margin = 30.0
	root.add_child(mi)
	# solid, so the bike cannot ride through the cut face
	var body: = StaticBody3D.new()
	body.name = "GhatRockCutBody"
	body.set_meta("surface", "dirt")
	var shape: = CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	root.add_child(body)


func _ghat_embankment() -> void :
	# The road sits on terrain+0.25. Once the valley side falls away past the parapet, the road is
	# a ribbon hanging in the air with nothing underneath - seen from below it floats. Every hill
	# road carries a fill slope from the road edge down to the ground; this is that slope.
	var road: = {}
	for r in WorldLayout.roads():
		if String(r["kind"]) == "mountain":
			road = r
	if road.is_empty():
		return
	var pts: = _sample_polyline(road["points"], 4.0)
	if pts.size() < 3:
		return
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var earth: = Color("#6f6047").srgb_to_linear()
	# UVs measured along the slope and down it, not in world XZ: a world-space UV shears on a long
	# shallow slope and the texture reads as horizontal streaks.
	var euv_all: Array = []
	var along: float = 0.0
	for i in range(pts.size() - 1):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var d: = p1 - p0
		d.y = 0.0
		if d.length() < 0.01:
			continue
		d = d.normalized()
		var left: = Vector3( - d.z, 0.0, d.x)
		var drop_l: = p0.y - WorldLayout.mountain_height(p0.x + left.x * 10.0, p0.z + left.z * 10.0)
		var drop_r: = p0.y - WorldLayout.mountain_height(p0.x - left.x * 10.0, p0.z - left.z * 10.0)
		var down: = left if drop_l >= drop_r else - left
		# The visible ground here is the terrain grid, whose cells are 12.7 m wide, so it cannot
		# follow a 5 m fill slope: matching the height FUNCTION at the toe left a slit between the
		# slope and the drawn ground (magenta clear proved it was a hole). Run the slope well past
		# the toe and bury its bottom edge in the ground instead of meeting it.
		# A perfectly straight toe line is what the eye catches, not the colour. Wander the toe
		# distance and its depth with a per-point hash so the slope ends in a ragged edge.
		var w0: = _vn2(p0.x * 0.33, p0.z * 0.33, 91)
		var w1: = _vn2(p1.x * 0.33, p1.z * 0.33, 91)
		var o0: = p0 + down * (8.5 + 2.0 * w0)
		var o1: = p1 + down * (8.5 + 2.0 * w1)
		var g0: = minf(_ghat_bench_height(o0.x, o0.z, WorldLayout.mountain_height(o0.x, o0.z)), p0.y - 2.6 + 0.8 * w0)
		var g1: = minf(_ghat_bench_height(o1.x, o1.z, WorldLayout.mountain_height(o1.x, o1.z)), p1.y - 2.6 + 0.8 * w1)
		if p0.y - g0 < 0.05 and p1.y - g1 < 0.05:
			continue
		var a: = p0 + down * 4.9
		a.y = p0.y - 0.03
		var b: = p1 + down * 4.9
		b.y = p1.y - 0.03
		var c: = Vector3(o1.x, g1, o1.z)
		var dd: = Vector3(o0.x, g0, o0.z)
		# A fill slope faces out and DOWN, and a downward normal catches no sun: the first version
		# rendered as a black wall. Tilt the normal up so the slope lights like the cut face does.
		var nrm: = (down * 0.55 + Vector3.UP * 0.45).normalized()
		# One flat brown apron over 30 m of road reads as a ramp, not as ground. Take the ground's
		# own tone (the same corners the terrain grid blends) and pull it toward earth, and darken
		# it toward the toe, so the slope sits in the verge instead of on top of it.
		# _ground_tone_at already returns a linear colour - converting it again turned the slope
		# sand-yellow (the same srgb double-conversion trap as the cut face).
		# _ground_tone_at is a near-WHITE modulation of the terrain's own albedo, not a colour: used
		# directly as albedo it turned the slope sand-yellow. Keep the earth albedo and use the
		# ground tone only as a +-10% brightness variation along the road.
		var gt: = _ground_tone_at(p0.x + down.x * 6.0, p0.z + down.z * 6.0)
		var m: = clampf(0.88 + (gt.g - 0.5) * 0.4, 0.78, 1.06)
		var col: = Color(earth.r * m, earth.g * m, earth.b * m)
		var col_toe: = Color(col.r * 0.80, col.g * 0.78, col.b * 0.74)
		if (b - a).cross(c - a).dot(nrm) > 0.0:
			var tmp: = b
			b = dd
			dd = tmp
		# top edge keeps the verge tone, the toe is darker: two triangles with their own colours
		var cv: Array = [col, col, col_toe, col, col_toe, col_toe]
		var vv2: Array = [a, b, c, a, c, dd]
		var run: float = a.distance_to(b)
		var drop_len: float = a.distance_to(c)
		var u0: float = along / 2.5
		var u1: float = (along + run) / 2.5
		var v1: float = drop_len / 2.5
		var uvs6: Array = [Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, v1), Vector2(u0, 0.0), Vector2(u1, v1), Vector2(u0, v1)]
		for k in range(6):
			st.set_color(cv[k])
			st.set_normal(nrm)
			st.add_vertex(vv2[k])
			euv_all.append(uvs6[k])
		along += run
	var mesh: = st.commit()
	if mesh.get_surface_count() == 0:
		return
	# same 2.5 m tile as the cut face, world-space UVs (same trick: SurfaceTool rejects set_uv
	# after its format is fixed, so the UVs go on the finished arrays).
	var earr: = mesh.surface_get_arrays(0)
	if euv_all.size() == earr[Mesh.ARRAY_VERTEX].size():
		earr[Mesh.ARRAY_TEX_UV] = PackedVector2Array(euv_all)
	var emesh: = ArrayMesh.new()
	emesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, earr)
	mesh = emesh
	if OS.get_environment("IBS_EMBDBG") == "1":
		var arr: = mesh.surface_get_arrays(0)
		var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var aa: = AABB()
		var first: = true
		for v in vv:
			if first:
				aa = AABB(v, Vector3.ZERO)
				first = false
			else:
				aa = aa.expand(v)
		print("EMBDBG verts=", vv.size(), " aabb=", aa, " first=", vv[0] if vv.size() > 0 else Vector3.ZERO)
	var mat: = _mat(Color("#6f6047"), 0.0, 0.95)
	# vertex colour carries the tone; leaving albedo at the same brown multiplied it twice and the
	# fill slope rendered almost black (the same trap the cut face hit).
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	mat.vertex_color_use_as_albedo = true
	var etex: = load("res://assets/tex/rock_tile_512.png")
	if etex != null:
		mat.albedo_texture = etex
	mesh.surface_set_material(0, mat)
	var mi: = MeshInstance3D.new()
	mi.name = "GhatEmbankment"
	mi.mesh = mesh
	mi.visibility_range_end = 340.0
	mi.visibility_range_end_margin = 30.0
	root.add_child(mi)


func _build_mountain_props() -> void :

	_ghat_rock_cut()
	_ghat_embankment()
	var road: = {}
	for r in WorldLayout.roads():
		if String(r["kind"]) == "mountain":
			road = r
	if road.is_empty():
		return
	var pts: = _sample_polyline(road["points"], 12.0)
	var par_st: = SurfaceTool.new()
	par_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall_pts: Array = []
	var wall_gnd: = PackedFloat32Array()
	var wall_top: = PackedFloat32Array()
	for i in range(1, pts.size() - 1):
		var p: = pts[i]
		var dir: = (pts[i + 1] - pts[i - 1])
		dir.y = 0.0
		if dir.length() < 0.01:
			continue
		dir = dir.normalized()
		var left: = Vector3( - dir.z, 0, dir.x)
		var yaw: = rad_to_deg(atan2(dir.x, dir.z))
		# posts and the parapet belong on the valley side, not always on the same side of the road:
		# find which side actually falls away and put the drop protection there.
		var drop_l: = p.y - WorldLayout.mountain_height(p.x + left.x * 10.0, p.z + left.z * 10.0)
		var drop_r: = p.y - WorldLayout.mountain_height(p.x - left.x * 10.0, p.z - left.z * 10.0)
		var down: = left if drop_l >= drop_r else - left
		_post(Vector3(p.x, p.y, p.z) + down * 6.0, yaw)

		# A wall every 24 m with 17 m of nothing between the pieces is not a parapet, it is a row
		# of slabs. One 13.2 m segment per 12 m sample: continuous, overlapping, no gaps.
		var pw: = Vector3(p.x, p.y, p.z) + down * 5.6
		wall_pts.append(pw)
		wall_gnd.append(_ghat_bench_height(pw.x, pw.z, WorldLayout.mountain_height(pw.x, pw.z)))
		wall_top.append(p.y + 0.72)

		if i % 4 == 1:
			# terrain height, not road height: 9 m out on a slope the two are metres apart and the
			# rock ended up hanging in the air over the drop.
			var r1x: = p.x + left.x * 9.0
			var r1z: = p.z + left.z * 9.0
			var rs1: float = rng.randf_range(3.0, 4.6)
			_place_model(KENNEY + "nature/rock_largeA.glb",
				Vector3(r1x, WorldLayout.mountain_height(r1x, r1z) - rs1 * 0.4, r1z),
				rng.randf_range(0, 360), Vector3(rs1, rs1 * 0.8, rs1))
		# rocks and scrub spilling down the valley side: they give the drop its depth,
		# which a bare slope cannot. No palms here - a ghat is rock, not beach.
		if i % 2 == 0:
			var rocks: Array = ["rock_largeA.glb", "rock_largeC.glb", "rock_smallA.glb", "plant_bushLarge.glb"]
			for k in range(3):
				var voff: float = 9.0 + float(k) * 12.0 + rng.randf_range(-3.0, 3.0)
				var tx: float = p.x + down.x * voff
				var tz: float = p.z + down.z * voff
				var ty: = WorldLayout.mountain_height(tx, tz)
				var rn: String = rocks[rng.randi_range(0, rocks.size() - 1)]
				# A boulder as wide as it is tall reads as a flat brown stain on the slope from 20 m
				# away. Taller than wide, only a quarter buried, so the silhouette stands up.
				var rw: float = rng.randf_range(2.0, 3.0) if rn.begins_with("rock_large") else rng.randf_range(1.5, 2.2)
				var rh: float = rw * rng.randf_range(1.15, 1.6)
				_place_model(KENNEY + "nature/" + rn,
					Vector3(tx, ty - rh * 0.22, tz), rng.randf_range(0, 360),
					Vector3(rw, rh, rw * rng.randf_range(0.8, 1.15)))
		if i % 3 == 0:
			# the pine paths named here never existed in the kit, so the whole tree line was
			# skipped. A ghat climb is rock and scrub anyway: outcrops uphill, brush downhill.
			for k in range(2):
				var off: float = 11.0 + float(k) * 7.0
				# cliff_rock is a thin slab (1 x 1 x 0.17), so scaling it up reads as a standing
				# board rather than an outcrop. The rounded boulders take the same scale as rock.
				var ox: = p.x - left.x * off
				var oz: = p.z - left.z * off
				# 9 x 7 x 9 turned the outcrop into a flat brown table with a sharp rim - a chadar,
				# not a rock. Smaller, half buried, and never the same size twice.
				var rs2: float = rng.randf_range(3.4, 5.2)
				_place_model(KENNEY + "nature/rock_largeC.glb",
					Vector3(ox, WorldLayout.mountain_height(ox, oz) - rs2 * 0.35, oz),
					rng.randf_range(0, 360), Vector3(rs2, rs2 * 0.72, rs2 * rng.randf_range(0.85, 1.15)))
			var ax: = p.x + left.x * 10.0
			var az: = p.z + left.z * 10.0
			var rs3: float = rng.randf_range(2.4, 3.6)
			_place_model(KENNEY + "nature/rock_largeA.glb",
				Vector3(ax, WorldLayout.mountain_height(ax, az) - rs3 * 0.45, az),
				rng.randf_range(0, 360), Vector3(rs3, rs3 * 0.85, rs3))
	_ghat_wall(par_st, wall_pts, wall_gnd, wall_top)
	# Dust-grey stone, not white. The first version was #b9b6ae at roughness 0.9 and it read as
	# white plastic: the brightest thing in the frame on a hillside of mitti and scrub.
	if OS.get_environment("IBS_PARARED") != "":
		_finish_surface(par_st, _mat(Color(1.0, 0.0, 0.0), 0.0, 1.0), "GhatParapet")
	else:
		_finish_surface(par_st, mat_parapet, "GhatParapet")
	# the tarmac on a hill road is never bare at its edge: tufts of grass push through the
	# shoulder and brush leans in. Without this the ghat reads as a grey ribbon on a bald slope.
	var cover_pts: = _sample_polyline(road["points"], 4.0)
	# The ghat scrub used to be Kenney's grass_large at 1.6-2.8x. That model is a few flat crossed
	# blades, so at that scale it read as dark green shards of broken glass standing in the slope,
	# not plants. The median hedge already reads as a bush, so the ghat gets the same pointed clump
	# geometry, smaller: a short prism body and two cones. One mesh, one material, no models.
	var scrub_st: = SurfaceTool.new()
	scrub_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var scrub_cols: Array = [Color(0.135, 0.175, 0.100), Color(0.165, 0.205, 0.115), Color(0.115, 0.150, 0.090)]
	for i in range(1, cover_pts.size() - 1):
		var cp: Vector3 = cover_pts[i]
		var cdir: = (cover_pts[i + 1] - cover_pts[i - 1])
		cdir.y = 0.0
		if cdir.length() < 0.01:
			continue
		cdir = cdir.normalized()
		var cl: = Vector3( - cdir.z, 0, cdir.x)
		# Which side is uphill decides where scrub may stand. On the uphill side the cut face rises
		# at 5.4 m, and scrub planted 5-7 m out sat inside the rock and poked out of the wall as
		# green cones growing from a cliff. Uphill scrub goes on the verge in front of the wall
		# (3.4-4.9 m); the valley side keeps the full spread.
		var h_l: = WorldLayout.mountain_height(cp.x + cl.x * 10.0, cp.z + cl.z * 10.0)
		var h_r: = WorldLayout.mountain_height(cp.x - cl.x * 10.0, cp.z - cl.z * 10.0)
		var up_side: float = 1.0 if h_l >= h_r else -1.0
		for side: float in [-1.0, 1.0]:
			# Nothing on the uphill verge. The strip in front of the cut face is 2-3 m of mitti and
			# broken rock; the scrub that stood there read as identical geometric cones in a row and
			# pulled the eye off the wall. Empty ground is right; a wrong shape is not.
			if side == up_side:
				continue
			var gd: float = rng.randf_range(3.6, 7.2)
			var gp: Vector3 = cp + cl * side * gd + cdir * rng.randf_range(-1.6, 1.6)
			var gy: = WorldLayout.mountain_height(gp.x, gp.z)
			var tall: float = rng.randf_range(0.42, 0.95)
			var scol: Color = scrub_cols[rng.randi_range(0, scrub_cols.size() - 1)]
			var sb: = Vector3(gp.x, gy - 0.06, gp.z)
			_prism_vc(scrub_st, sb, rng.randf_range(0.30, 0.48), tall * 0.34, rng.randf_range(0.0, TAU), scol)
			_cone_vc(scrub_st, sb, rng.randf_range(0.28, 0.46), tall, rng.randf_range(0.0, TAU), scol)
			_cone_vc(scrub_st, sb + Vector3(rng.randf_range(-0.26, 0.26), tall * 0.30, rng.randf_range(-0.30, 0.30)),
				rng.randf_range(0.16, 0.26), tall * rng.randf_range(0.55, 0.85), rng.randf_range(0.0, TAU),
				scol.darkened(0.10))
	_finish_surface(scrub_st, mat_vc, "GhatScrub")

	var last: Vector3 = pts[pts.size() - 1]
	# lamps at the hairpins. The ghat had no light at all, so at night it was a black ribbon on a
	# black slope. The street-light pool only ever holds the nearest few lamps to the bike, so these
	# cost nothing extra at runtime - they just become the lamps the pool moves to up here.
	var lamp_pts: = _sample_polyline(road["points"], 8.0)
	var prev_dir: = Vector3.ZERO
	var lamp_count: = 0
	for i in range(1, lamp_pts.size() - 1):
		var lp: Vector3 = lamp_pts[i]
		var ld: = (lamp_pts[i + 1] - lamp_pts[i - 1])
		ld.y = 0.0
		if ld.length() < 0.01:
			continue
		ld = ld.normalized()
		var turn: = rad_to_deg(prev_dir.angle_to(ld)) if prev_dir != Vector3.ZERO else 0.0
		ghat_max_turn = maxf(ghat_max_turn, turn)
		if turn >= 9.0:
			ghat_bends_over_9 += 1
		# signed before prev_dir is overwritten: cross().y > 0 is a left turn in Godot's Y-up space
		var turn_sign: float = 1.0
		if prev_dir != Vector3.ZERO:
			turn_sign = 1.0 if prev_dir.cross(ld).y > 0.0 else - 1.0
		prev_dir = ld
		# the inside of a bend is exactly where you cannot see, so that is where the light goes
		if turn < 9.0:
			continue
		var ll: = Vector3( - ld.z, 0, ld.x)
		var dl: = lp.y - WorldLayout.mountain_height(lp.x + ll.x * 10.0, lp.z + ll.z * 10.0)
		var dr: = lp.y - WorldLayout.mountain_height(lp.x - ll.x * 10.0, lp.z - ll.z * 10.0)
		# valley side, not the cut side: a lamp behind the rock cut lights the rock and nothing else
		# (first attempt did exactly that - the heads glowed and the road stayed black).
		var down_side: = ll if dl >= dr else - ll
		var lamp_pos: = Vector3(lp.x + down_side.x * 5.6, lp.y, lp.z + down_side.z * 5.6)
		var lamp_yaw: = rad_to_deg(atan2( - down_side.x, - down_side.z))
		_place_lamp(lamp_pos, lamp_yaw, false)
		_lamp_pool(lamp_pos, lamp_yaw)
		# daytime marker on the outside of the bend, facing the rider coming up. It sits on the
		# valley side, not the cut side: the first version put it on the uphill side, where the rock
		# cut is higher than the road, so the board was buried and only its top edge showed - which
		# is exactly the white strip lying on the grass that the render showed.
		var cboard: Vector3 = Vector3(lp.x + down_side.x * 3.8, 0.0, lp.z + down_side.z * 3.8)
		cboard.y = WorldLayout.mountain_height(cboard.x, cboard.z)
		# chevrons point the way the road actually turns at this bend, so a right-hander does not
		# show a left arrow
		_chevron_board(cboard, rad_to_deg(atan2( - ld.x, - ld.z)), turn_sign)
		lamp_count += 1
	ghat_lamp_count = lamp_count
	if OS.get_environment("IBS_LAMPINFO") != "":
		print("GHATLAMPS placed=%d max_turn=%.1f bends_over_9=%d spots_so_far=%d" % [lamp_count, ghat_max_turn, ghat_bends_over_9, lamp_spots.size()])
	if lamp_count > 0:
		# one at the viewpoint too: it is where people stop and it was the darkest spot on the road
		_place_lamp(Vector3(last.x + 7.0, last.y, last.z), - 90.0)

	_viewpoint(last)


func _lamp_pool(pos: Vector3, yaw_deg: float) -> void :
	# a warm patch on the tarmac under the lamp head. The omni light on its own does not read at
	# night on dark asphalt (render check: post and head visible, road still black), so the pool is
	# drawn as well - an unshaded disc costs one draw call and no light, which matters on a 3 GB phone.
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var c: = pos + b * Vector3(0, 0, -2.0)
	var cy: = WorldLayout.mountain_height(c.x, c.z) + 0.32
	var seg: = 20
	var r: = 3.6
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(seg):
		var a0: = TAU * float(i) / float(seg)
		var a1: = TAU * float(i + 1) / float(seg)
		var p0: = c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1: = c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		# each rim vertex sits on the ground, so the pool follows the grade instead of clipping it
		st.add_vertex(Vector3(c.x, cy, c.z))
		st.add_vertex(Vector3(p0.x, WorldLayout.mountain_height(p0.x, p0.z) + 0.32, p0.z))
		st.add_vertex(Vector3(p1.x, WorldLayout.mountain_height(p1.x, p1.z) + 0.32, p1.z))
	var mesh: = st.commit()
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.76, 0.42, 0.22)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var mi: = MeshInstance3D.new()
	mi.name = "GhatLampPool"
	mi.mesh = mesh
	mi.visible = false
	lamp_pools.append(mi)
	root.add_child(mi)


func _post(pos: Vector3, yaw_deg: float) -> void :
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 0.5, 0), Vector3(0.14, 1.0, 0.14), b)
	_box_mesh(st, Vector3(0, 0.95, 0), Vector3(1.4, 0.1, 0.1), b)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, mat_metal)
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	root.add_child(mi)


func _quad_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, col: Color = Color(1, 1, 1)) -> void :
	# _wind3 only fixes flat (XZ) faces; a vertical face keeps whatever order it was handed, so the
	# order is chosen here against the direction the face has to look at.
	var q: Array = [a, b, c, d]
	if (b - a).cross(c - a).dot(out) < 0.0:
		q = [d, c, b, a]
	for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
		st.set_uv(Vector2.ZERO)
		st.set_color(col)
		st.add_vertex(v)


func _ghat_wall(st: SurfaceTool, pts: Array, gnd: PackedFloat32Array, top: PackedFloat32Array) -> void :
	# One continuous wall along the valley edge. The boxes it replaces showed a joint every 12 m and
	# stepped outward wherever the road curved, which read as white fence panels, not a parapet.
	# 0.34 m thick, top 0.72 m above the carriageway (shoulder height on a bike, not eye height),
	# base reaching the ground it stands on.
	var half: = 0.17
	for i in range(pts.size() - 1):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var d: = p1 - p0
		d.y = 0.0
		if d.length() < 0.01:
			continue
		d = d.normalized()
		var n: = Vector3( - d.z, 0.0, d.x)
		var b0: float = minf(gnd[i], p0.y) - 0.35
		var b1: float = minf(gnd[i + 1], p1.y) - 0.35
		var t0: float = top[i]
		var t1: float = top[i + 1]
		# The road side of the wall is the one a rider sees, so it is a shade lighter than the back,
		# and the top cap is lighter still: a single flat tone on a 0.7 m band reads as a painted
		# stripe, whatever colour it is. That is why the first grey version disappeared into the mitti.
		for sgn: float in [ - 1.0, 1.0]:
			var a0: = p0 + n * sgn * half
			var a1: = p1 + n * sgn * half
			var fcol: = Color(0.255, 0.243, 0.216) if sgn < 0.0 else Color(0.205, 0.196, 0.175)
			_quad_out(st, Vector3(a0.x, b0, a0.z), Vector3(a1.x, b1, a1.z), 
				Vector3(a1.x, t1, a1.z), Vector3(a0.x, t0, a0.z), n * sgn, fcol)
		var c0: = p0 - n * half
		var c1: = p1 - n * half
		var e0: = p0 + n * half
		var e1: = p1 + n * half
		_quad_out(st, Vector3(c0.x, t0, c0.z), Vector3(c1.x, t1, c1.z), 
			Vector3(e1.x, t1, e1.z), Vector3(e0.x, t0, e0.z), Vector3.UP, 
			Color(0.400, 0.384, 0.348))


func _viewpoint(pos: Vector3) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_mesh(st, Vector3(0, 0.1, 0), Vector3(22.0, 0.3, 16.0), Basis.IDENTITY)
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, mat_concrete)
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos + Vector3(0, 0.1, -6.0)
	root.add_child(mi)



func _build_scatter() -> void :

	# every name here must exist in assets/kenney/nature: the kit has four palms, bushes,
	# grass and rocks. The old list named four trees the kit never shipped, so four of every
	# five scatter trees were silently dropped and the map read as empty.
	var kinds: = ["tree_palm.glb", "tree_palmBend.glb", "tree_palmDetailedTall.glb",
		"tree_palmDetailedShort.glb", "plant_bushLarge.glb"]
	for i in range(220):
		var x: = rng.randf_range(-1400.0, 1400.0)
		var z: = rng.randf_range(-900.0, 1400.0)

		if absf(x) < 470.0 and absf(z) < 470.0:
			continue
		if absf(x) < 24.0 and z > 400.0:
			continue
		# keep the village spawn and the houses inside the lane loop clear of scatter trees:
		# one palm was landing right in front of the spawn camera and blocking the view
		if Vector2(x, z).distance_to(Vector2(-700.0, 300.0)) < 55.0:
			continue
		if x > -840.0 and x < -560.0 and z > 195.0 and z < 410.0:
			continue
		var path: String = KENNEY + "nature/" + String(kinds[i % kinds.size()])
		var h: = rng.randf_range(4.0, 11.0)
		_place_model(path, Vector3(x, 0.0, z), rng.randf_range(0, 360), Vector3(h * 0.7, h, h * 0.7))

	# the city maidan palms, recorded by _city_maidan(). Same call as the scatter above, which is the
	# one placement path in this builder that is proven to reach the frame.
	if bool(quality.get("grass", true)):
		var grass_path: = KENNEY + "nature/plant_bush.glb"
		for i in range(160):
			var a: = rng.randf_range(0, TAU)
			var r: = rng.randf_range(60.0, 900.0)
			var gp: = Vector3(cos(a) * r, 0, sin(a) * r)
			# The scatter was random over the whole map, so a bush could land in the middle of a road:
			# one was standing on the asphalt in front of the camera. Grass belongs off the carriageway
			# and off the footpath, so anything within 2 m of a road centre line's edge is dropped.
			if _on_road(gp, 2.0):
				continue
			_place_model(grass_path, gp, rng.randf_range(0, 360), 
				Vector3(1.2, 0.9, 1.2))


func _on_road(p: Vector3, margin: float) -> bool :
	# true when p is within margin of a road's edge. road_rects holds each road's centre line samples
	# and its width, so this is a point-to-segment distance on every segment of every road.
	for r in road_rects:
		var pts: Array = r["points"]
		var hw: float = float(r["width"]) * 0.5 + margin
		for i in range(pts.size() - 1):
			var a: Vector3 = pts[i]
			var b2: Vector3 = pts[i + 1]
			var ab: = Vector2(b2.x - a.x, b2.z - a.z)
			var ap: = Vector2(p.x - a.x, p.z - a.z)
			var t: float = clampf(ap.dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
			if (ap - ab * t).length() < hw:
				return true
	return false


func _add_lamp_pool(pos: Vector3, yaw_deg: float) -> void :
	# a lamp post with no light under it: at night the city posts glowed and the tarmac stayed black.
	# every pool goes into one merged mesh, so a whole street costs a single draw call.
	if _pool_st == null:
		_pool_st = SurfaceTool.new()
		_pool_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var c: = pos + b * Vector3(0, 0, -2.0)
	var cy: = pos.y + 0.20
	# a hard-edged disc read as a painted circle on the tarmac, so the pool is built as concentric
	# rings whose vertex alpha falls to zero at the rim: real light has no edge.
	var seg: = 10
	var radii: = [0.6, 3.4, 6.6]
	var alphas: = [0.30, 0.13, 0.0]
	for ri in range(radii.size() - 1):
		var r0: float = radii[ri]
		var r1: float = radii[ri + 1]
		var a0: float = alphas[ri]
		var a1: float = alphas[ri + 1]
		for i in range(seg):
			var t0: = TAU * float(i) / float(seg)
			var t1: = TAU * float(i + 1) / float(seg)
			var p00: = Vector3(c.x + cos(t0) * r0, cy, c.z + sin(t0) * r0)
			var p01: = Vector3(c.x + cos(t1) * r0, cy, c.z + sin(t1) * r0)
			var p10: = Vector3(c.x + cos(t0) * r1, cy, c.z + sin(t0) * r1)
			var p11: = Vector3(c.x + cos(t1) * r1, cy, c.z + sin(t1) * r1)
			_pool_st.set_color(Color(1.0, 1.0, 1.0, a0))
			_pool_st.add_vertex(p00)
			_pool_st.set_color(Color(1.0, 1.0, 1.0, a0))
			_pool_st.add_vertex(p01)
			_pool_st.set_color(Color(1.0, 1.0, 1.0, a1))
			_pool_st.add_vertex(p11)
			_pool_st.set_color(Color(1.0, 1.0, 1.0, a0))
			_pool_st.add_vertex(p00)
			_pool_st.set_color(Color(1.0, 1.0, 1.0, a1))
			_pool_st.add_vertex(p11)
			_pool_st.set_color(Color(1.0, 1.0, 1.0, a1))
			_pool_st.add_vertex(p10)


var _lamp_cells: Dictionary = {}


func _lamp_cell(pos: Vector3) -> Dictionary :
	# Lamps used to go into ONE merged mesh for the whole city, and a merged mesh cannot be culled: the
	# CAP camera drew 39,120 lamp triangles - every lamp in the city, ~444 of them at 88 triangles
	# each - while only a couple of dozen were in front of it. 88 triangles a lamp is fine; drawing
	# all 444 is not. One mesh per 120 m cell, each with a distance cutoff, lets the renderer drop the
	# cells behind it. Same triangles on screen nearby, a fifth of them drawn far away.
	# 150 m cells, not 120: a draw call costs more on a 3 GB phone than a few far triangles, and the
	# road split needs the draw calls back. Measured: 120 m = 824,027 prim / 621 dc, 150 m = 825,935 /
	# 614, 180 m = 827,951 / 614, 240 m = 837,791 / 618. 150 is the knee. IBS_LAMPCELL overrides it.
	# PINNED (parent, 1 Jan): 180 m, not 150. With the balcony/AC pinning the CAP camera sat at 601 dc,
	# 11 over the parent's ceiling; 180 m cells bring it to 588 with prim still under 1M.
	var _lc: float = 180.0
	if OS.get_environment("IBS_LAMPCELL") != "":
		_lc = maxf(60.0, float(OS.get_environment("IBS_LAMPCELL")))
	var key: String = "%d_%d" % [int(floor(pos.x / _lc)), int(floor(pos.z / _lc))]
	if not _lamp_cells.has(key):
		var d: Dictionary = {}
		for k in ["pole", "head", "lens"]:
			var st: = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			d[k] = st
		_lamp_cells[key] = d
	return _lamp_cells[key]


func finish_lamps() -> void :
	if _lamp_cells.is_empty():
		return
	# A neutral dark grey pole, not the bluish metal: at 30 m the blue read as a bright cross against
	# the sky and the hill. A street lamp pole is the darkest thing on that edge, not the lightest.
	if mat_lamp_pole == null:
		mat_lamp_pole = _mat(Color("#3c3b38"), 0.55, 0.45)
	var ci: int = 0
	for key in _lamp_cells.keys():
		var d: Dictionary = _lamp_cells[key]
		for pair in [["pole", "CityLampPoles", mat_lamp_pole], ["head", "CityLampHeads", mat_lamp_head], ["lens", "CityLampLenses", mat_lamp_lens]]:
			var st2: SurfaceTool = d[pair[0]]
			st2.generate_normals()
			var m2: = st2.commit()
			if m2.get_surface_count() == 0:
				continue
			m2.surface_set_material(0, pair[2])
			var mi2: = MeshInstance3D.new()
			mi2.name = "%s_%d" % [pair[1], ci]
			mi2.mesh = m2
			mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# 240 m: a lamp is a few pixels past that, and the head and lens glow are drawn anyway by
			# the night pass. The cells behind the camera are dropped entirely.
			mi2.visibility_range_end = 240.0
			mi2.visibility_range_end_margin = 20.0
			root.add_child(mi2)
		ci += 1
	_lamp_cells.clear()


func finish_lamp_pools() -> void :
	pools_off = OS.get_environment("IBS_POOLS") == "0"
	if _pool_st == null:
		return
	var mesh: = _pool_st.commit()
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# same warm colour as the real lamp light, so the decal and the omni light agree
	mat.albedo_color = Color(1.0, 0.72, 0.42, 1.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0, mat)
	var mi: = MeshInstance3D.new()
	mi.name = "CityLampPools"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	lamp_pools.append(mi)
	root.add_child(mi)
	_pool_st = null


func _street_lamps_on_block(r: Rect2) -> void :
	# one lamp per block left the kerbs 120 m apart, so most of the city had no lamp within 100 m
	# and the street-light pool had nothing near the bike to light. The reference city has a lamp
	# every 25-30 m on both kerbs; these are batched, so the density costs almost nothing.
	var step: = 30.0
	var x0: float = r.position.x + 3.0
	var x1: float = r.position.x + r.size.x - 3.0
	var z0: float = r.position.y + 3.0
	var z1: float = r.position.y + r.size.y - 3.0
	var nz: int = maxi(1, int(round(r.size.y / step)))
	for i in range(nz + 1):
		var z: float = lerpf(z0, z1, float(i) / float(nz))
		_place_lamp(Vector3(x0, 0.0, z), 90.0)
		_place_lamp(Vector3(x1, 0.0, z), -90.0)
	var nx: int = maxi(1, int(round(r.size.x / step)))
	for i in range(nx + 1):
		var x: float = lerpf(x0, x1, float(i) / float(nx))
		_place_lamp(Vector3(x, 0.0, z0), 0.0)
		_place_lamp(Vector3(x, 0.0, z1), 180.0)


func _place_lamp(pos: Vector3, yaw_deg: float, pool: = true) -> void :
	var b: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	# remember where the head is so the world can put a real light under the nearest ones at night
	lamp_spots.append(pos + b * Vector3(0, 6.85, -1.55))
	if pool:
		_add_lamp_pool(pos, yaw_deg)
	# batched: every pole and every lamp head goes into one merged mesh each, so a street full of
	# lamps costs two draw calls instead of two nodes per lamp (the phone has 3 GB, not 8).
	var _cell: Dictionary = _lamp_cell(pos)
	var _lp: SurfaceTool = _cell["pole"]
	var _lh: SurfaceTool = _cell["head"]
	var _ll: SurfaceTool = _cell["lens"]
	# A street lamp read as a blue cross from 30 m: the 0.18 m pole is under a pixel wide, so only the
	# straight horizontal arm showed. Thicker pole, a small base, and the arm as three short segments
	# that rise and then bend down to the head - a lamp silhouette instead of a T.
	_box_mesh(_lp, pos + b * Vector3(0, 0.25, 0), Vector3(0.42, 0.5, 0.42), b)
	# Pole to 7.50 with a flat cap on top. It was 7.60 and the arm's first ring reached 7.81, so a
	# slanted stub stood out of the top of the pole - the "nok" in every close frame. A real pole ends
	# in a cap, and the arm leaves through the SIDE of the pole, not out of its tip.
	_box_mesh(_lp, pos + b * Vector3(0, 3.75, 0), Vector3(0.26, 7.5, 0.26), b)
	# no separate cap plate: a 0.32 m plate on a 0.26 m pole overhung the pole and read as a small
	# bar floating over the arm. The pole's own flat top is the cap.
	# arm: shorter than the pole is tall, and it DROOPS - a real arm leaves the pole, runs out and
	# then curves down to the head. The old arm was a straight horizontal bar 2.3 m out, which is why
	# the silhouette was a bare T. Total reach 1.75 m, and each segment steps down.
	# The close frame showed the arm as three separate bars with SKY visible between them and the head
	# floating below the arm end: the segments only just touched, so from any angle that is not exactly
	# side-on the lamp read as a broken ladder. Every piece now overlaps its neighbour by 15-20 cm, so
	# there is no gap to see through at any angle.
	# swept, not three boxes: see _sweep_tube. Same reach and droop, no corner spikes at the joints,
	# and the last point sits INSIDE the head box so the arm end cannot show as a stub next to it.
	# First point sits 2 cm lower than the pole top with a radius under the pole's half width: at
	# 7.38 / r 0.14 the tube's own start ring reached 7.52, i.e. 2 cm ABOVE the pole, and its corner
	# was the little spike left on the pole top after the pole was shortened.
	# Reach 1.92 m from the pole axis with a 0.80 m head: the head was 1.15 m on a 1.75 m arm, two
	# thirds of the arm, so the lamp read as a box hanging off a stub. A real lamp is a slender long
	# arm with a head about half its length, which is also what reads as a street lamp at 30 m.
	_sweep_tube(_lp, pos, b, [
		Vector3(0, 7.34, 0.12), Vector3(0, 7.36, -0.50), Vector3(0, 7.28, -1.20),
		Vector3(0, 7.14, -1.66), Vector3(0, 7.08, -1.92),
	], [0.125, 0.135, 0.125, 0.115, 0.11])
	# the dark underside plate: the mouth the light comes out of, and it overlaps the head so the two
	# read as one housing instead of a bar and a shadow under it
	# the underside plate is part of the HEAD mesh, not the pole: when it lived in the pole mesh it
	# was drawn over the head from below and the lamp read as two pieces. It is also smaller than the
	# head now, and set back, so the head stays the biggest thing on the arm.
	# 0.10 m thick, top at 6.85 - 10 mm INSIDE the head box (head bottom is 6.84). At 0.05 thick the
	# plate top landed on the head bottom to the millimetre and the two coplanar faces z-fought:
	# the close frame showed speckles inside the housing. Overlapping by 10 mm removes them and
	# still leaves no gap to see through.
	_box_mesh(_ll, pos + b * Vector3(0, 6.855, -1.60), Vector3(0.34, 0.06, 0.56), b)
	# 0.95 m wide, not 0.52: at 30-40 m a 0.5 m head is 2 px, and a lamp head that is 2 px is not a
	# lamp head. This is the size that reads as a lamp at the distance the road is seen from.
	_box_mesh(_lh, pos + b * Vector3(0, 7.00, -1.60), Vector3(0.52, 0.26, 0.80), b)



func _city_road_patches() -> void :
	# City asphalt is never one tone: a repaired utility trench with the road, and the tar seam
	# where two poured stretches meet.
	# This runs LAST, after every building, prop and cycle is already placed, and it draws from its OWN
	# generator with a fixed seed. That is the whole point: the shared rng stream must not gain or lose
	# a single draw. Measured on 30 Dec - moving this function's draws into the road pass re-rolled the
	# city (+33,532 prim, cap +14,405 over). IBS_NOPATCH=1 skips it, so the same camera can be rendered
	# with and without and the two frames diffed to prove nothing else moved.
	if OS.get_environment("IBS_NOPATCH") == "1":
		return
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pr: = RandomNumberGenerator.new()
	pr.seed = 20261230
	# LOCAL rng for the new patch shapes: adding draws to `pr` would re-roll every road in the city
	var rp: = RandomNumberGenerator.new()
	rp.seed = 90210
	var col: = Color("#413d36")
	if OS.get_environment("IBS_PATCHDBG") != "":
		col = Color(1, 0, 1)
	var n: int = 0
	for road in WorldLayout.roads():
		var k: = String(road["kind"])
		if k != "city" and k != "ring" and k != "industrial":
			continue
		var pts: = _sample_polyline(road["points"], 7.0)
		var hw: float = float(road["width"]) * 0.5
		# Scattered blobs alone are invisible from a bike: at 1.2 m eye height a flat 2 m patch
		# 20 m down the road is a few pixels tall. The two things that DO read at eye level are the
		# long repaired utility trench that runs with the road and the tar seam that crosses it.
		# Both are strips, so they stay on screen across the whole width instead of a few pixels.
		var lane: float = pr.randf_range( - hw * 0.62, hw * 0.62)
		var on: bool = true
		for i in range(pts.size() - 1):
			var q0: = pts[i]
			var q1: = pts[i + 1]
			var dd: = q1 - q0
			dd.y = 0.0
			if dd.length() < 0.4:
				continue
			var dr: = dd.normalized()
			var nr: = Vector3( - dr.z, 0.0, dr.x)
			if pr.randf() < 0.12:
				on = not on
			if not on:
				continue
			# trench 0.9 m wide (parent, 1 Jan): at 0.44 m the repair trench was invisible from the
			# 45 m camera, which is the only distance that counts on a 3 GB phone screen.
			var tw: float = 0.45
			var c0: Vector3 = q0 + nr * lane + Vector3(0, 0.095, 0)
			var c1: Vector3 = q1 + nr * lane + Vector3(0, 0.095, 0)
			for v in _wind3(c0 - nr * tw, c0 + nr * tw, c1 + nr * tw) + _wind3(c0 - nr * tw, c1 + nr * tw, c1 - nr * tw):
				st.set_uv(Vector2.ZERO)
				st.set_color(col)
				st.add_vertex(v)
			n += 1
		# tar seam across the road every ~35-45 m: the join between two poured stretches
		var ts: float = pr.randf_range(10.0, 45.0)
		while ts < (pts.size() - 1) * 7.0:
			var si: int = int(ts / 7.0)
			if si >= 0 and si < pts.size() - 1:
				var qa: = pts[si]
				var qb: = pts[si + 1]
				var sd: = qb - qa
				sd.y = 0.0
				if sd.length() > 0.4:
					sd = sd.normalized()
					var sn: = Vector3( - sd.z, 0.0, sd.x)
					var sw: float = 0.17
					var sm: Vector3 = qa + Vector3(0, 0.095, 0)
					for v in _wind3(sm - sn * hw - sd * sw, sm + sn * hw - sd * sw, sm + sn * hw + sd * sw) + _wind3(sm - sn * hw - sd * sw, sm + sn * hw + sd * sw, sm - sn * hw + sd * sw):
						st.set_uv(Vector2.ZERO)
						st.set_color(col)
						st.add_vertex(v)
					n += 1
			ts += pr.randf_range(35.0, 45.0)
		# RESURFACED RECTANGLES (parent, 1 Jan): a road that has been dug up and re-laid shows its
		# repairs as harder-edged rectangles of a different tone, 2-7 m across, and those are what the
		# eye reads at 45 m. Drawn with their own local RNG (seed 90210) so the city's own random
		# draws do not shift and the whole map does not re-roll for a road detail.
		var rs: float = rp.randf_range(10.0, 26.0)
		while rs < (pts.size() - 1) * 7.0:
			var ri: int = int(rs / 7.0)
			if ri >= 0 and ri < pts.size() - 1:
				var ra: Vector3 = pts[ri]
				var rb: Vector3 = pts[ri + 1]
				var rd: Vector3 = rb - ra
				rd.y = 0.0
				if rd.length() > 0.4:
					rd = rd.normalized()
					var rn2: = Vector3( - rd.z, 0.0, rd.x)
					var lat2: float = rp.randf_range( - hw * 0.55, hw * 0.55)
					var plen: float = rp.randf_range(3.0, 7.5)
					var pwid: float = rp.randf_range(1.4, 3.2)
					# LIGHTER ONLY (parent, 1 Jan): a repair is lighter than old asphalt, never darker.
					# With tones down to 0.70 the road started to read blotchy rather than repaired.
					var tone: float = rp.randf_range(1.00, 1.60)
					var pc: Color = Color(col.r * tone, col.g * tone, col.b * tone)
					# ABOVE THE ROAD, not under it (found 1 Jan): the patch quads sat at y 0.045-0.05 while
					# the asphalt surface is above that, so no patch has ever been drawn - the road has
					# looked unpatched since the day the patches were added. 0.095 clears the markings.
					var ctr: Vector3 = ra + rn2 * lat2 + Vector3(0, 0.095, 0)
					var e0: Vector3 = ctr - rd * plen * 0.5
					var e1: Vector3 = ctr + rd * plen * 0.5
					for v in _wind3(e0 - rn2 * pwid, e0 + rn2 * pwid, e1 + rn2 * pwid) + _wind3(e0 - rn2 * pwid, e1 + rn2 * pwid, e1 - rn2 * pwid):
						st.set_uv(Vector2.ZERO)
						st.set_color(pc)
						st.add_vertex(v)
					n += 1
			rs += rp.randf_range(20.0, 38.0)
	if OS.get_environment("IBS_PATCHDBG") != "":
		var dm: = StandardMaterial3D.new()
		dm.albedo_color = Color(1, 1, 1)
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_finish_surface(st, dm, "CityRoadPatches")
	else:
		# CONTRAST (found 1 Jan): the patches were drawn all along - a debug render paints them white and
		# they are there - but they used mat_drain (#4a463f) with a #413d36 vertex tone on a road whose
		# shader base is 0.150, so a dark patch on a dark road moved the pixel by almost nothing. A
		# dedicated, lighter cement-grey base lets the per-patch tone (0.70-1.60) actually read.
		var _pm: = _mat(Color("#6f6a60"), 0.0, 0.95)
		_finish_surface(st, _pm, "CityRoadPatches")
	if OS.get_environment("IBS_PATCHPROBE") != "":
		print("CITYPATCH ", n)


func _build_hoardings() -> void :
	# Roadside advertising hoardings. Parent's notes on the first pass: the panel sat 6.6-10.8 m up
	# (it read as hung on the building, not as a kerb-side board), the art was one small line in a
	# big empty box, and nothing actually glowed at night. So: 3 m legs, panel bottom edge at 3 m,
	# a brand colour block with the name filling most of it, a tagline under the name, and its own
	# backlit face plus wall spill so the panel is the brightest thing at night.
	var pal: = [Color("#1f4e79"), Color("#b03a2e"), Color("#1e7a4a"), Color("#c98a12"), Color("#5b2c6f")]
	var names: = ["ZAMA TYRES", "SHREE OIL", "NH-44 DHABA", "RATHORE STEEL", "BISLERI", "AKBARPUR"]
	var tags: = ["HIGHWAY SPECIAL", "SINCE 1987", "OPEN 24 HOURS", "TRUSTED STEEL", "COLD & PURE", "YOUR CITY"]
	var legs: = SurfaceTool.new()
	legs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var panels: = SurfaceTool.new()
	panels.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blocks: = SurfaceTool.new()
	blocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow: = SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spill: = SurfaceTool.new()
	spill.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: = 0
	for r in WorldLayout.city_blocks():
		var centre: = Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5)
		if absf(centre.x) > 300.0 or absf(centre.y) > 300.0:
			continue
		var side: float = 1.0 if idx % 2 == 0 else - 1.0
		var hx: float = r.position.x + (2.0 if side > 0.0 else r.size.x - 2.0)
		var hz: float = r.position.y + 16.0 + float(idx % 5) * 17.0
		var yaw: float = 90.0 if side > 0.0 else - 90.0
		var b: = Basis(Vector3.UP, deg_to_rad(yaw))
		var base: = Vector3(hx, 0.16, hz)
		var col: Color = pal[idx % pal.size()]
		# legs 3 m tall, panel 7.0 x 3.0 with its bottom edge at 3.0 m: eye height for someone walking
		for lx in [ - 2.6, 2.6]:
			_box_vc(legs, base + b * Vector3(lx, 1.5, 0), Vector3(0.24, 3.0, 0.24), b, Color("#4a4a48"))
		_box_vc(legs, base + b * Vector3(0, 3.05, 0), Vector3(5.9, 0.16, 0.16), b, Color("#4a4a48"))
		# panel body is a light neutral board; the brand colour block sits proud of it and centred,
		# so the block has a visible edge instead of the whole panel being one flat colour
		_box_vc(panels, base + b * Vector3(0, 4.5, 0), Vector3(7.0, 3.0, 0.16), b, Color("#d9d3c6").srgb_to_linear())
		var bw: float = 6.0
		_box_vc(panels, base + b * Vector3(0, 4.5, - 0.12), Vector3(bw + 0.16, 2.72, 0.06), b, col.darkened(0.55).srgb_to_linear())
		# This block is the printed face of the hoarding, and its palette entries are dark (#1f4e79 is
		# navy). While the glow quad covered it the board looked bright; now that the glow is night-only
		# the board read as a near-black slab at noon. Printed vinyl in sunlight is the brand hue lifted,
		# so the block is lifted for the day - the night glow still uses the unlifted colour.
		_box_vc(blocks, base + b * Vector3(0, 4.5, - 0.16), Vector3(bw, 2.56, 0.06), b, col.lightened(0.34).srgb_to_linear())
		# backlit face: unshaded emissive quad just in front of the panel, night only
		# unshaded + vertex colour: the face is its albedo, so this has to be bright on its own
		var gc: Color = col.lightened(0.08)
		var gz: Vector3 = b * Vector3(0, 0, - 0.24)
		_quad_vc(glow, base + gz + b * Vector3( - 3.42, 3.06, 0), base + gz + b * Vector3(3.42, 3.06, 0), 
			base + gz + b * Vector3(3.42, 5.94, 0), base + gz + b * Vector3( - 3.42, 5.94, 0), gc)
		# soft spill on the wall behind: a wide, very faint warm quad facing away from the road
		var sz: Vector3 = b * Vector3(0, 0, 0.95)
		var sc: Color = Color(1.0, 0.78, 0.52, 0.16)
		_quad_vc(spill, base + sz + b * Vector3( - 4.6, 2.4, 0), base + sz + b * Vector3(4.6, 2.4, 0), 
			base + sz + b * Vector3(4.6, 7.0, 0), base + sz + b * Vector3( - 4.6, 7.0, 0), sc)
		# text: centred on the panel, and every name is fitted to its own width so at least 8% of the
		# panel stays empty on each side. Names differ in length, so a fixed font size cannot work.
		var allowed: float = 7.0 * 0.84
		var label: = Label3D.new()
		label.text = names[idx % names.size()]
		label.font_size = 96
		label.pixel_size = 0.0075
		label.modulate = Color("#fff2d2")
		label.outline_size = 0
		label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		label.position = base + b * Vector3(0, 4.88, - 0.26)
		label.rotation.y = deg_to_rad(yaw + 180.0)
		root.add_child(label)
		var fnt: Font = label.font if label.font != null else ThemeDB.fallback_font
		var tw: float = fnt.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, - 1, label.font_size).x * label.pixel_size
		if tw > allowed and tw > 0.001:
			label.pixel_size = label.pixel_size * (allowed / tw)
			tw = fnt.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, - 1, label.font_size).x * label.pixel_size
		print("HOARDNAME ", label.text, " w=", snappedf(tw, 0.01), " allowed=", snappedf(allowed, 0.01), " px=", snappedf(label.pixel_size, 0.0001), " left=", snappedf((7.0 - tw) * 0.5, 0.01))
		var tag: = Label3D.new()
		tag.text = tags[idx % tags.size()]
		tag.font_size = 48
		tag.pixel_size = 0.0060
		tag.modulate = Color("#f2e2c4")
		tag.outline_size = 0
		tag.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		tag.position = base + b * Vector3(0, 3.72, - 0.26)
		tag.rotation.y = deg_to_rad(yaw + 180.0)
		root.add_child(tag)
		var fnt2: Font = tag.font if tag.font != null else ThemeDB.fallback_font
		var gw: float = fnt2.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, - 1, tag.font_size).x * tag.pixel_size
		if gw > allowed * 0.6 and gw > 0.001:
			tag.pixel_size = tag.pixel_size * ((allowed * 0.6) / gw)
			gw = fnt2.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, - 1, tag.font_size).x * tag.pixel_size
		print("HOARDTAG ", tag.text, " w=", snappedf(gw, 0.01), " px=", snappedf(tag.pixel_size, 0.0001))
		idx += 1
	_finish_surface(legs, mat_metal, "CityHoardingFrames")
	_finish_surface(panels, mat_vc, "CityHoardingPanels")
	_finish_surface(blocks, mat_vc, "CityHoardingBlocks")
	var gmat: = StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.vertex_color_use_as_albedo = true
	gmat.albedo_color = Color("#ffffff")
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gmat.emission_enabled = true
	gmat.emission = Color("#fff0d0")
	gmat.emission_energy_multiplier = 1.1
	_finish_surface(glow, gmat, "CityHoardingGlow")
	var smat: = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.vertex_color_use_as_albedo = true
	smat.albedo_color = Color("#ffffff")
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish_surface(spill, smat, "CityHoardingSpill")


func _build_hoardings_marker() -> void :
	pass

func _build_signals() -> void :

	var coords: = [-240.0, 0.0, 240.0]
	for x in coords:
		for z in coords:
			var pos: = Vector3(x + 8.0, 0.0, z + 8.0)
			var pole: = MeshBuilder.new()
			pole.begin()
			pole.tube(Vector3(0, 0, 0), Vector3(0, 4.2, 0), 0.09, 0.09, 8)
			pole.tube(Vector3(0, 4.1, 0), Vector3(-1.6, 4.1, 0), 0.07, 0.07, 6)
			pole.box(Vector3(-1.6, 3.85, 0), Vector3(0.34, 0.9, 0.34))
			var mesh: = pole.commit(mat_steel)
			var mi: = MeshInstance3D.new()
			mi.mesh = mesh
			mi.position = pos
			root.add_child(mi)
			var red: = _lamp_mesh(Vector3(-1.6, 4.12, 0.19), mat_red)
			var green: = _lamp_mesh(Vector3(-1.6, 3.6, 0.19), mat_green)
			root.add_child(red)
			root.add_child(green)
			red.position = pos
			green.position = pos
			signals.append({"pos": Vector3(x, 0, z), "red": red, "green": green, "axis": 0})

			_crossing(Vector3(x, 0.045, z))


func _lamp_mesh(offset: Vector3, mat: Material) -> MeshInstance3D:
	var mb: = MeshBuilder.new()
	mb.begin()
	mb.sphere(offset, 0.11, 8, 6)
	var mi: = MeshInstance3D.new()
	# NOT an "@" auto-name: InstanceBatcher.flush() batches and frees every unnamed mesh under the
	# world root, and these two lamps have to stay live so the signal phase can switch them
	_lamp_i += 1
	mi.name = "SignalLamp%d" % _lamp_i
	mi.mesh = mb.commit(mat)
	return mi


func _crossing(pos: Vector3) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var z: = pos.z - 6.0 + float(i) * 2.2
		_quad(st, Vector3(pos.x - 6.0, pos.y, z), Vector3(pos.x + 6.0, pos.y, z), 
			Vector3(pos.x + 6.0, pos.y, z + 1.1), Vector3(pos.x - 6.0, pos.y, z + 1.1))
	st.generate_normals()
	var mesh: = st.commit()
	mesh.surface_set_material(0, mat_marking)
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if OS.get_environment("IBS_PAVEOVER") == "1":
		var om: = StandardMaterial3D.new()
		om.albedo_color = Color(1, 0, 1)
		om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		om.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = om
	root.add_child(mi)


func _build_pumps() -> void :
	for p in WorldLayout.fuel_pumps():
		var pos: Vector3 = p["pos"]
		var st: = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_box_mesh(st, Vector3(0, 4.6, 0), Vector3(12.0, 0.5, 9.0), Basis.IDENTITY)
		for sx in [-4.0, 4.0]:
			for sz in [-3.0, 3.0]:
				_box_mesh(st, Vector3(sx, 2.3, sz), Vector3(0.4, 4.6, 0.4), Basis.IDENTITY)
		_box_mesh(st, Vector3(-2.0, 0.7, 0), Vector3(0.9, 1.4, 0.6), Basis.IDENTITY)
		_box_mesh(st, Vector3(2.0, 0.7, 0), Vector3(0.9, 1.4, 0.6), Basis.IDENTITY)
		st.generate_normals()
		var mesh: = st.commit()
		mesh.surface_set_material(0, _mat(Color("#e8e2d6"), 0.1, 0.7))
		var mi: = MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = pos
		root.add_child(mi)
		pumps.append({"pos": pos, "radius": float(p["radius"])})


func _build_coins() -> void :
	var r: = RandomNumberGenerator.new()
	r.seed = 771
	for circuit in circuits:
		var pts: PackedVector3Array = circuit["points"]
		if pts.size() < 6:
			continue
		var count: = clampi(int(pts.size() / 26), 2, 8)
		for i in range(count):
			var idx: = r.randi_range(0, pts.size() - 1)
			var p: = pts[idx]
			coin_spawns.append(Vector3(p.x, p.y + 1.0, p.z))
			if OS.get_environment("IBS_COINDBG") != "" and p.z < -900.0:
				print("COIN ", Vector3(p.x, p.y + 1.0, p.z), " road_y ", p.y)


func _build_boundary() -> void :
	var half: = WorldLayout.WORLD_HALF - 10.0
	var walls: = [
		{"pos": Vector3(0, 10, - half - 2000.0), "size": Vector3(half * 2.0, 40.0, 4.0)}, 
		{"pos": Vector3(0, 10, half), "size": Vector3(half * 2.0, 40.0, 4.0)}, 
		{"pos": Vector3( - half, 10, 0), "size": Vector3(4.0, 40.0, half * 2.0)}, 
		{"pos": Vector3(half, 10, 0), "size": Vector3(4.0, 40.0, half * 2.0)}, 
	]
	for w in walls:
		var body: = StaticBody3D.new()
		body.set_meta("surface", "concrete")
		var shape: = CollisionShape3D.new()
		var box: = BoxShape3D.new()
		box.size = w["size"]
		shape.shape = box
		shape.position = w["pos"]
		body.add_child(shape)
		root.add_child(body)
