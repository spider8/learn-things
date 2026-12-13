#!/bin/bash
awk '{ sub(/^user=/, "", $4); n[$4]++ } END { for (u in n) print u, n[u] }' "$1" | sort
