#!/bin/bash
arquivo="minhas notas.txt"
echo "umas notas" > "$arquivo"
# Sem aspas, o nome vira dois: o wc recebe "minhas" e "notas.txt".
wc -l $arquivo
wc -l "$arquivo"
