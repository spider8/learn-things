#!/bin/bash
read -r name g1 g2 g3
echo "$name: $(( (g1 + g2 + g3) / 3 ))"
