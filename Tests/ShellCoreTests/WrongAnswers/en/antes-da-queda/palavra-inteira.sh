#!/bin/bash
# The first line of $3 that has the text $2, with the $1 lines before it.
before=$1
text=$2
file=$3
grep -w -m1 -F -B "$before" -e "$text" "$file"
