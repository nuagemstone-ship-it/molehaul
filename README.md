# Molehaul

Arm-swinging cave mining for Quest. Find stones, sell them, buy a pickaxe, dig deeper.

## Get it
Every change to this repo builds a new APK. The newest one is always here:
https://github.com/nuagemstone-ship-it/molehaul/releases/latest/download/Molehaul.apk

## Controls in VR
| Do this | What happens |
|---|---|
| Push the ground, walls or water | Run, jump, shove off, swim |
| Squeeze grip on a wall, ledge, rope or vine | Hold on, pull yourself up |
| Grip a stone | Carry it at the angle you grabbed it, let go to throw |
| Trigger near a stone | Put it in your pouch |
| Grip the pouch on your belt, tip it over the barrel | Sell what falls in |
| A or X | Pickaxe in or out of that hand; grip its handle with the other hand to pass it |
| Hold B or Y | Back to camp |
| Right stick | Turn |
| Leaf glider: both grips in the air, arms wide | Glide |

## Before a public release
`test.keystore` is a throwaway signing key for test builds, and anyone can see it. Sign the version you publish with your own private key and never upload that key.

## Change things
- Prices, ore values, starting movement numbers: `scripts/game.gd`
- Paw behaviour: `scripts/paw.gd` (hands) and `scripts/player.gd` (body)
- Cave shape: edit `tools/cavegen.py`, then run it and `tools/bake.gd` (instructions at the top)
- Sounds: replace any `.wav` in `audio/`
- Tests: `godot --headless --path . res://tests/test.tscn`

Progress saves by itself in `user://molehaul.json`. Delete that file to start over.
