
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
