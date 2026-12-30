#!/bin/bash
# Change the value of a key in a config file, in the file itself.
# Usage: bash set-value.sh file key value
file=$1
key=$2
value=$3
key_re=$(printf '%s\n' "$key" | sed 's/[][\.*^$]/\\&/g')
value_sed=$(printf '%s\n' "$value" | sed 's/[\&|]/\\&/g')
if ! grep -i -q "^$key_re = " "$file"; then
  echo "set-value.sh: key not found: $key" >&2
  exit 1
fi
sed -i '' "s|^\($key_re = \).*|\1$value_sed|" "$file"
