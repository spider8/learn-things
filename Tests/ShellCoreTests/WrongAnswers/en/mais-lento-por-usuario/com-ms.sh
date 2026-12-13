#!/bin/bash
awk '$4 ~ /^user=/ { u = substr($4, 6); t = substr($6, 6); if (t > m[u]) m[u] = t } END { for (u in m) print u, m[u] }' "$1" | sort
