#!/bin/bash
file=${1:-sales.csv}
cut -d, -f2 "$file" | sort -u
