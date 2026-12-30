#!/bin/bash
# A primeira linha de $3 que tem o texto $2, com as $1 linhas de antes.
antes=$1
texto=$2
arquivo=$3
grep -i -m1 -F -B "$antes" -e "$texto" "$arquivo"
