#!/bin/bash
awk '$4 ~ /^user=/ { n[$4]++ } END { for (u in n) print u, n[u] }' "$1" | sort
