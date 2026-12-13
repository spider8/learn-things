#!/bin/bash
# Imprime o bloco do banco de dados: da linha "# Banco de dados" até a
# primeira linha vazia depois dela.
sed -n '/^# Banco de dados$/,/^$/p' "$1"
