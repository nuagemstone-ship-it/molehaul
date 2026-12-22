"""Builds every model of the game: python tools/blender/build.py   (needs: pip install bpy numpy scikit-image)
Then run tools/bake.gd to turn them into res://models/*.res"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import ores, gear, nature, camp
if __name__ == "__main__":
    [os.remove(os.path.join(OUT, f)) for f in os.listdir(OUT)]
    ores.all_ores(); ores.loot(); gear.all_gear(); nature.all_nature(); camp.all_camp()
    report()
