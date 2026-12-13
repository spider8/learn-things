#!/bin/bash
awk -F: '{ s = $NF; l[s] = (s in l) ? l[s] "," $1 : $1 } END { for (s in l) print s ": " l[s] }' "$1" | sort
