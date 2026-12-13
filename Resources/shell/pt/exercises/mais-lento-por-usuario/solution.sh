#!/bin/bash
# O maior tempo de cada usuário no log, em ordem alfabética.
sed -n 's/.*user=\([a-z]*\) .*took=\([0-9]*\)ms.*/\1 \2/p' "$1" | sort -k1,1 -k2,2nr | awk '!visto[$1]++'
