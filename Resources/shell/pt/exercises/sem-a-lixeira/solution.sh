#!/bin/bash
# Quantos arquivos há em $1, fora de qualquer pasta chamada trash.
folder=$1
find "$folder" -type d -name trash -prune -o -type f -print | wc -l | tr -d ' '
