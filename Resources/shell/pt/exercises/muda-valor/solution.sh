#!/bin/bash
# Troca o valor de uma chave num arquivo de configuração, no próprio arquivo.
# Uso: bash muda-valor.sh arquivo chave valor
arquivo=$1
chave=$2
valor=$3
if ! grep -q "^$chave = " "$arquivo"; then
  echo "muda-valor.sh: chave não encontrada: $chave" >&2
  exit 1
fi
sed -i '' "s|^$chave = .*|$chave = $valor|" "$arquivo"
