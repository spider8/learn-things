#!/bin/bash
# How many lines each user has in the log, in alphabetical order.
awk '$4 ~ /^user=/ { sub(/^user=/, "", $4); n[$4]++ } END { for (u in n) print u, n[u] }' "$1" | sort
