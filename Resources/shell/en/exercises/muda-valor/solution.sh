#!/bin/bash
# Change the value of a key in a config file, in the file itself.
# Usage: bash set-value.sh file key value
file=$1
key=$2
value=$3
if ! grep -q "^$key = " "$file"; then
  echo "set-value.sh: key not found: $key" >&2
  exit 1
fi
sed -i '' "s|^$key = .*|$key = $value|" "$file"
