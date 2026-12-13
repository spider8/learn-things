#!/bin/bash
sed -n 's/.*user=\([a-z]*\) .*took=\([0-9]*\)ms.*/\1 \2/p' "$1" | awk '!s[$1]++' | sort
