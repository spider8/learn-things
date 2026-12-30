#!/bin/bash
# Each user's longest time in the log, in alphabetical order.
sed -n 's/.*user=\([^ ]*\) .*took=\([0-9]*\)ms.*/\1 \2/p' "$1" | sort -k1,1 -k2,2nr | awk '!seen[$1]++'
