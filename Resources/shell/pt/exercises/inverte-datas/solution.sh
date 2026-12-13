#!/bin/bash
# Imprime o arquivo com cada data AAAA-MM-DD trocada por DD/MM/AAAA.
sed -E 's|([0-9]{4})-([0-9]{2})-([0-9]{2})|\3/\2/\1|g' "$1"
