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

## Test
    godot --headless --path . res://tests/toy_test.tscn

Checks the body rules, then plays the toy by itself (glue the pot, place it, roots too full and empty, spit, coins in the chest, hide in the grass).

## Export
Presets for Web (no threads) and Android in `export_presets.cfg`. Output goes to `../build/` (not committed).
