# Kenney assets (CC0)

All files in this folder are by **Kenney** (www.kenney.nl), released under
**Creative Commons Zero (CC0 1.0)**: public domain, free for any use, commercial
too, no attribution required. We credit him anyway. Licence text: `LICENSE-kenney.txt`.

Fetched from the public GitHub mirror `shorepine/kenney` (the Kenney site itself
is not reachable from the build machine).

| Pack | Used for |
|---|---|
| Tiny Town | ground grass and flowers, trees, forest edge, board, signpost, well, mushrooms, pot (and its shards), resin, house wall and window |
| Tiny Farm | sunflower, bushes, soil bed, sprout, seed, pebble, mud, sheep, cow, chicken, fence |
| Tiny Dungeon | chest, stand (pedestal), barrel, shelf, table, house floor |
| Pixel Platformer | side-view grass and earth, sky/clouds/hills background, water colour, coin |
| Emote Pack (Pixel, Style 1) | speech-bubble icons over characters (! ? zzz ...) |

How they are used: `tools/make_pixel_pack.py` picks tiles, composes a few
(pond, forest row, long table, room) and writes `art/packs/prato_pixel/`.
The grass clumps are drawn by that script in Kenney's own greens.
Everything that moves (wind, parting grass, water shimmer, animals, emotes) is
animated by the game's code (`scenes/plane_world.gd`).

Made here, not by Kenney: the Heroes and Novecento (`tools/pixel_heroes.py`), the slime (code),
music by `tools/make_music.py`.
