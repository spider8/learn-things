#!/bin/bash
# Prende a chave só no começo: port também muda port_tls.
file=$1
key=$2
value=$3
key_re=$(printf '%s\n' "$key" | sed 's/[][\.*^$]/\\&/g')
value_sed=$(printf '%s\n' "$value" | sed 's/[\&|]/\\&/g')
if ! grep -q "^$key_re" "$file"; then
  echo "set-value.sh: chave não encontrada: $key" >&2
  exit 1
fi
sed -i '' "s|^\($key_re.* = \).*|\1$value_sed|" "$file"
