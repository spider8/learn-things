#!/bin/bash
read -r name g1 g2 g3
echo "$name: $(echo "scale=2; ($g1 + $g2 + $g3) / 3" | bc)"
