#!/bin/bash
file="my notes.txt"
echo "some notes" > "$file"
# Without quotes, the name splits in two: wc gets "my" and "notes.txt".
wc -l $file
wc -l "$file"
