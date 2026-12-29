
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
