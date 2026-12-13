#!/bin/bash
# Uma linha por shell, com os logins que o usam, em ordem alfabética.
sort -t: -k1,1 "$1" | awk -F: '{ s = $NF; l[s] = (s in l) ? l[s] "," $1 : $1 } END { for (s in l) print s ": " l[s] }' | sort
