#!/bin/bash
# List the regions in the CSV given as argument (or sales.csv), in order and without repeats.
file=${1:-sales.csv}
tail -n +2 "$file" | cut -d, -f2 | sort | uniq
