#!/bin/bash
awk 'NR > 1 { t += $4 * $5 } END { printf "total: %.2f\n", t }' "$1"
