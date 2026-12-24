#!/bin/bash
file="my list.txt"
echo "bread and coffee" > "$file"
# Without quotes, the name splits in two: wc gets "my" and "list.txt".
wc -l $file
wc -l "$file"
