#!/bin/bash
# Add up quantity times price for every sale in the CSV.
awk -F, 'NR > 1 { total += $4 * $5 } END { printf "total: %.2f\n", total }' "$1"
