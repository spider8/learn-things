#!/bin/bash
arquivo="minha lista.txt"
echo "pão e café" > "$arquivo"
# Sem aspas, o nome vira dois: o wc recebe "minha" e "lista.txt".
wc -l $arquivo
wc -l "$arquivo"
