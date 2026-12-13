#!/bin/bash
# One line per shell, with the logins that use it, in alphabetical order.
sort -t: -k1,1 "$1" | awk -F: '{ s = $NF; l[s] = (s in l) ? l[s] "," $1 : $1 } END { for (s in l) print s ": " l[s] }' | sort
