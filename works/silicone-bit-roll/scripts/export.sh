#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for preset in coarse fine fine_plus_adapters; do
  name="$preset"
  [[ "$preset" != fine_plus_adapters ]] || name=mixed
  python3 scripts/generate.py --preset "$preset" --output "$tmp/$name" --slice-check --previews
  mkdir -p output/3d-print/"$name" output/previews/"$name" output/validation/"$name"
  cp "$tmp/$name"/{tray,lid,pin_comb}.stl "$tmp/$name/bit_roll_mold.3mf" output/3d-print/"$name/"
  cp "$tmp/$name"/{layout,assembly,rolled,closed_inspection,snap_section,hinge_section,hinge_closed_section,plate}.png output/previews/"$name/"
  cp "$tmp/$name"/{cast_reference.stl,validation.json} output/validation/"$name/"
done
