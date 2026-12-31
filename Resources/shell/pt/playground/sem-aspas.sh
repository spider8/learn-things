#!/bin/bash
file="my list.txt"
echo "pão e café" > "$file"
# Sem aspas, o nome vira dois: o wc recebe "my" e "list.txt".
wc -l $file
wc -l "$file"
