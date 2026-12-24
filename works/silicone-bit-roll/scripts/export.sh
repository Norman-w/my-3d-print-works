#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p output/3d-print output/validation output/previews
for target in trial_tray trial_comb; do
  openscad --hardwarnings --export-format binstl -D "target=\"$target\"" -o "output/3d-print/bit_roll_$target-v0.1.stl" src/model.scad
done
openscad --hardwarnings --export-format binstl -D 'target="trial_cast"' -o output/validation/bit_roll_trial_cast-v0.1.stl src/model.scad
openscad -o output/previews/trial_mold_isometric_axes.png --imgsize=1280,900 --camera=0,0,0,54.7356,0,45,200 --viewall --autocenter --projection=o --view=axes src/model.scad
openscad -o output/previews/full_layout_isometric_axes.png --imgsize=1500,900 --camera=0,0,0,54.7356,0,45,200 --viewall --autocenter --projection=o --view=axes -D 'target="full_layout"' src/model.scad
