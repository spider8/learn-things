#!/bin/bash
# Troca o valor de uma chave num arquivo de configuração, no próprio arquivo.
# Uso: bash set-value.sh arquivo chave valor
file=$1
key=$2
value=$3
key_re=$(printf '%s\n' "$key" | sed 's/[][\.*^$]/\\&/g')
value_sed=$(printf '%s\n' "$value" | sed 's/[\&|]/\\&/g')
if ! grep -i -q "^$key_re = " "$file"; then
  echo "set-value.sh: chave não encontrada: $key" >&2
  exit 1
fi
sed -i '' "s|^\($key_re = \).*|\1$value_sed|" "$file"
