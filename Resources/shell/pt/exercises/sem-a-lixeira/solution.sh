#!/bin/bash
# Quantos arquivos há em $1, fora de qualquer pasta chamada lixo.
pasta=$1
find "$pasta" -type d -name lixo -prune -o -type f -print | wc -l | tr -d ' '
