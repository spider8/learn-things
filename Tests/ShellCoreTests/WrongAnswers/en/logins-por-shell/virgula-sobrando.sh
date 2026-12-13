#!/bin/bash
sort -t: -k1,1 "$1" | awk -F: '{ l[$NF] = l[$NF] $1 "," } END { for (s in l) print s ": " l[s] }' | sort
