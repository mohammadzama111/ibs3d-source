# Gotchas - mistakes already paid for, so nobody pays again

## A painted detail placed at the wrong depth never draws, and it looks like "the feature is off"
The shop board panel is 0.18 m thick, so its front face sits at `bz + 0.09`. The frame and the
lettering were placed at `bz + 0.03`, i.e. INSIDE the panel. They were in the scene, counted in the
prims, and completely invisible. Two renders were spent wondering why the border did not show before
anyone measured the panel's own thickness.

Rule: before adding anything to a face, compute where that face actually is (centre + half depth) and
put the detail at least 3 cm proud of it. A detail flush with a face z-fights or hides.

## A sign needs ink, not a tint of its own paint
The first border was `board_colour.darkened(0.72)` at 9 cm. On a cream board that is a slightly
darker cream: at 15 m the board still read as a blank panel. A sign is read by contrast - 16 cm of
near-black ink on a light painted board - and by word groups with gaps, uneven heights and a
shirorekha, not equal bars on one line (equal bars read as a barcode).

Rule: judge every sign from the distance the player actually reads it at (12-15 m at 1280 px), never
from a close-up.

## A flat panel on a wall reads as a box glued to it
The jali screen was one 1.6 x 1.5 box in a single cream colour. From the road it looked like a crate
stuck on the facade, not a pierced screen. A dark frame with slats and ties reads as a jali and costs
the same number of prims.

## A cantilevered slab with nothing under it reads as a floating object
The balcony chhajja is a 12 cm slab 2 m above the balcony floor, hanging 1.2 m out. Bright concrete
against a shadowed wall, it read as a grey slab floating in the air - the parent called it a misplaced
world object, and was right to. `IBS_NOCHHAJJA=1` drops the chhajjas from a still so the A/B settles
what an unexplained object is before anyone guesses.

Rule: when a shape is unexplained, A/B it out of the build and compare stills. Do not guess.
