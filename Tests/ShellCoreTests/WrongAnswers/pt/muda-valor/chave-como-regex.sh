#!/bin/bash
file=$1
key=$2
value=$3
value_sed=$(printf '%s\n' "$value" | sed 's/[\&|]/\\&/g')
if ! grep -q "^$key = " "$file"; then
  echo "set-value.sh: chave não encontrada: $key" >&2
  exit 1
fi
sed -i '' "s|^\($key = \).*|\1$value_sed|" "$file"
