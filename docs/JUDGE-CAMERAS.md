# Cameras that judge the work

Three fixed cameras, used for every graphics pass. Numbers and judging are separate jobs: the cap
camera is for tris/draw calls, the other two are where a change has to be visible to the eye.

Run a still with:
`xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe IBS_NOTRAFFIC=1 IBS_CAMAT="<cam>" \
  /workspace/tc/Godot_v4.8-stable_linux.x86_64 --path . --rendering-driver opengl3 \
  --resolution 1280x720 scenes/abstill.tscn -- <tag> 0 13`

| name | IBS_CAMAT | what it is for |
| --- | --- | --- |
| CAP | (none; the spawn pose 0, 2.07, 44.4) | tris / draw calls only, traffic ON (drop IBS_NOTRAFFIC). Judging anything at 45 m is a mistake: everything is 12 px wide there. |
| JUDGE-A street | `25.2,1.2,13.5,0,0,-1,9` | eye height, 9 m from a shopfront, standing on the road just off the kerb: asphalt, kerb, footpath and the shop all in frame. (The old A `25.2,1.5,13.5,0,0,1,10` was INSIDE the building body - the camera sat behind the front wall and what looked like an empty maidan was the block interior. Never judge from that one.) |
| JUDGE-B shopfront | `25.2,1.6,13.2,0,0,1,4.5` | 4.5 m from a shop shutter, whole opening in frame. |

Why these two: the owner's complaint is that the city looks like boxes. A box reads as a box at 5-10 m,
not at 45 m. Every pass must show its change in A or B, plus a 2x crop of the changed area.

Building centres near the spawn (from IBS_BLDPROBE): (25.2, 0, 23.5), (-25.4, 0, 23.5),
(59.4, 0, 23.5), (-59.5, 0, 23.5).
