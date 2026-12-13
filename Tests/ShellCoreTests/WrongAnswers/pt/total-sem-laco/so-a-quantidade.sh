#!/bin/bash
awk -F, 'NR > 1 { t += $4 } END { printf "total: %.2f\n", t }' "$1"
