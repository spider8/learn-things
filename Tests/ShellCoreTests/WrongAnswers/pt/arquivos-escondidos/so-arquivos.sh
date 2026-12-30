#!/bin/bash
v=0
o=0
for f in "$1"/*; do [ -f "$f" ] && v=$((v + 1)); done
for f in "$1"/.*; do [ -f "$f" ] && o=$((o + 1)); done
echo "visíveis: $v"
echo "ocultos: $o"
