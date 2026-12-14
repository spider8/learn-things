#!/bin/bash
arquivo=$1
chave=$2
valor=$3
valor_sed=$(printf '%s\n' "$valor" | sed 's/[\&|]/\\&/g')
if ! grep -q "^$chave = " "$arquivo"; then
  echo "muda-valor.sh: chave não encontrada: $chave" >&2
  exit 1
fi
sed -i '' "s|^\($chave = \).*|\1$valor_sed|" "$arquivo"
