# SLAYME mobile: phase 1, the slime toy

A separate Godot 4.7 project for the mobile redesign (design doc: `bibbia/proposta-mobile-v02.md` in the project files). The PC prototype at the repository root is untouched.

Phase 1 answers one question: **is it fun to play with the slime for five minutes, with no goal?**

## What is in it
- A strip of meadow seen from the side, at grass level, portrait first (720x1280, expands to any phone).
- The body (`gameplay/body_model.gd`, pure logic): volume and weight per item, items sort by weight inside (heavy at the bottom), spit releases the top one, recipes combine inside (3 shards + resin = glued pot), capacity, speed and size from what is inside. Bigger, never stronger.
- The slime on screen (`scenes/slime.gd`): a ring of springs that swells, squashes, flattens and wobbles; items visible inside.
- The toy (`scenes/toy.gd`): tall grass that parts (flat and small = hidden), a tree with resin, a pot stand, roots only a small slime fits under, coins and a chest.

## Controls (touch; the mouse works as a finger)
Tap the meadow to move. Tap a thing to swallow it or use it. Tap the slime to spit. Hold the slime to flatten. Drag from the slime to throw. Hold a thing to look at it.

## Rules kept from the prototype
- No names, texts, numbers or images in code: `data/rules.json` (numbers), `data/items.json` (items and recipes), `data/world.json` (layout), `data/names.json`, `data/text/en.json`, art in `art/packs/<pack>/manifest.json`.
- `core/` autoloads (Hooks, Rules, Content, Art) are copied from the PC prototype.
- Exception agreed in the design doc: the slime's shape is computed (it must deform); its colours come from the art pack (`ui.slime_skin`).
- Placeholder art and sounds: `python3 tools/make_toy_art.py`.

## Art (m06)
- Active pack: `prato_pixel` (rules `art.pack`), made by `python3 tools/make_pixel_pack.py [kenney checkout]` from **Kenney's CC0 tiles** (`art/sources/kenney/`, see `CREDITS.md` there). Ids it lacks come from its base pack `linea_viva` (manifest `"base"`).
- Images are separate sprites; the code animates and populates: wind on grass, plants and trees, grass that parts around the slime, pond shimmer (shader), animals that graze and flee, emote bubbles.
- Heroes and Novecento: `tools/pixel_heroes.py`. Music: `tools/make_music.py`.

## Days (m06)
All days run on the plane engine (`scenes/plane_meadow.gd` on `scenes/plane_world.gd`), layout `data/meadow_dN.json`, lines `data/dialogue/meadow_dN.json`:
1. on the line (side view); 2. the line opens into the plane, 4 directions; 3. open from the start, 2 pots + 1 sprout, the Heroes come twice, Gig goes to see them (talk to him first, or don't). Blue mushroom: throw it at the Heroes and they nap.

## Test
    godot --headless --path . res://tests/toy_test.tscn
    godot --headless --fixed-fps 60 --path . res://tests/slice_test.tscn   # prologue, days 1-3, home, end
    godot --headless --fixed-fps 60 --path . res://tests/plane_test.tscn   # Heroes on the plane, mushroom, Gig
    godot --headless --fixed-fps 60 --path . res://tests/dimensions_test.tscn

Checks the body rules, then plays the toy by itself (glue the pot, place it, roots too full and empty, spit, coins in the chest, hide in the grass).

## Export
Presets for Web (no threads) and Android in `export_presets.cfg`. Output goes to `../build/` (not committed).
