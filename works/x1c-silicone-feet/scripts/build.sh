#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p output/{3d-print,previews,validation}
SCAD=src/x1c_silicone_feet.scad
for kind in mold pad spreader spreader_medium spreader_small tpu; do
  case "$kind" in
    pad) dest=output/validation/pad_cast_reference_v0.1.stl;;
    mold) dest=output/3d-print/x1c_mold_trial_v0.1.stl;;
    *) dest=output/3d-print/x1c_${kind}_trial_v0.2.stl;;
  esac
  openscad -D "part=\"$kind\"" -o "$dest" "$SCAD"
done
openscad -D 'part="diagram"' --render --projection=o --view=axes --imgsize=1500,850 --camera=0,0,8,54.7356,0,45,400 -o output/previews/x1c_feet_v0.2_isometric_axes.png "$SCAD"
