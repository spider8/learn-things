#!/bin/bash
# A primeira linha de $3 que tem o texto $2, com as $1 linhas de antes.
before=$1
text=$2
file=$3
grep -w -m1 -F -B "$before" -e "$text" "$file"
