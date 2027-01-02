"""Picks the monster for every stage from the MONSTER environment variable. Hound is the default."""
import importlib
import os

NAME = os.environ.get("MONSTER", "StalkerHound")
model = importlib.import_module({"StalkerHound": "hound", "RukoLurker": "lurker"}[NAME])
cfg = lambda key, default: getattr(model, key, default)
