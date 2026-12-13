#!/bin/bash
read -r nome n1 n2 n3
media=$(echo "scale=3; ($n1 + $n2 + $n3) / 3" | bc)
printf '%s: %.2f\n' "$nome" "$media"
