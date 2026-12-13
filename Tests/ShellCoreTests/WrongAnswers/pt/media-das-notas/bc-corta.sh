#!/bin/bash
read -r nome n1 n2 n3
echo "$nome: $(echo "scale=2; ($n1 + $n2 + $n3) / 3" | bc)"
