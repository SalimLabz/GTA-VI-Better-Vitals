"""Rebuild the precomposed panel from original mod textures (requires Pillow)."""
from pathlib import Path
from PIL import Image
here=Path(__file__).resolve().parent
base=Image.open(here/'panel.png').convert('RGBA').resize((1196,84),Image.Resampling.LANCZOS)
for x,w in [(1,119),(120,89),(209,89)]:
    track=Image.open(here/'track.png').convert('RGBA').resize((w*4,72),Image.Resampling.LANCZOS)
    base.alpha_composite(track,(x*4,6))
base.save(here.parent/'payload'/'BetterVitals'/'base.png')
