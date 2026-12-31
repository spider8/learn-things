#!/bin/bash
read -r name g1 g2 g3
average=$(echo "scale=3; ($g1 + $g2 + $g3) / 3" | bc)
printf '%s: %.2f\n' "$name" "$average"
