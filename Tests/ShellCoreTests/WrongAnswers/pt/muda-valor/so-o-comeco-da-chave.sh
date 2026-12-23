#!/bin/bash
# Prende a chave só no começo: porta também muda porta_tls.
arquivo=$1
chave=$2
valor=$3
chave_re=$(printf '%s\n' "$chave" | sed 's/[][\.*^$]/\\&/g')
valor_sed=$(printf '%s\n' "$valor" | sed 's/[\&|]/\\&/g')
if ! grep -q "^$chave_re" "$arquivo"; then
  echo "muda-valor.sh: chave não encontrada: $chave" >&2
  exit 1
fi
sed -i '' "s|^\($chave_re.* = \).*|\1$valor_sed|" "$arquivo"
