# Molehaul

Arm-swinging cave mining for Quest. Find stones, sell them, buy a pickaxe, dig deeper.

## Get it
Every change to this repo builds a new APK. The newest one is always here:
https://github.com/nuagemstone-ship-it/molehaul/releases/latest/download/Molehaul.apk

## Controls in VR
| Do this | What happens |
|---|---|
| Push the ground, walls or water | Run, jump, shove off, swim (you weigh nothing in water) |
| Squeeze grip on a wall, ledge, rope or vine | Hold on, pull yourself up |
| Squeeze grip in water | Hold on to the water and pull yourself along |
| Grip a stone, tool or backpack | Carry it, let go to drop or throw |
| Trigger near a stone | Straight into your backpack |
| A or X | Tool onto your belt, or back in your hand (it stays there without squeezing) |
| Reach over your shoulder and grip | Take your backpack off. Let go back there to wear it again |
| Tip the backpack over the big barrel | Sells what falls in. Throwing the whole backpack in works too |
| Hold B or Y | Back to camp |
| Right stick | Turn |
| Leaf glider: both grips in the air, arms wide | Glide |

Tools and backpacks never come back by themselves. The blue chest in camp brings back what you left somewhere.
Coins buy levels, levels unlock tabs in the shop. The red button in camp starts over when you hold it for 3 seconds.

## Before a public release
`test.keystore` is a throwaway signing key for test builds, and anyone can see it. Sign the version you publish with your own private key and never upload that key.

## Change things
- Prices, levels, what the shop sells, ore values, movement numbers: `scripts/game.gd`
- Hands: `scripts/paw.gd`, body and swimming: `scripts/player.gd`, tools and backpacks: `scripts/gear.gd`
- Models: `python tools/blender/build.py`, then `godot --headless --script res://tools/bake.gd` (instructions at the top of the files)
- Caves: edit `tools/cavegen.py` (`CEILING_ORES` and `UNDERWATER_ORES` are off), run it, then `tools/bake.gd`
- Sounds: `python tools/make_audio.py <folder with the Kenney packs>`, or replace any `.wav` in `audio/`
- Tests: `godot --headless --path . res://tests/test.tscn`

Progress saves by itself in `user://molehaul.json`.

## Credits
- Impact, RPG, casino, interface and jingle recordings by Kenney (kenney.nl), CC0, mixed by `tools/make_audio.py`
- Font: Lilita One, SIL Open Font License, see `fonts/LILITA-ONE-LICENSE.txt`
- Everything else is made for this game
