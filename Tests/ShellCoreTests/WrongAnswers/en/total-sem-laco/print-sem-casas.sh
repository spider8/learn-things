#!/bin/bash
awk -F, 'NR > 1 { t += $4 * $5 } END { print "total: " t }' "$1"
