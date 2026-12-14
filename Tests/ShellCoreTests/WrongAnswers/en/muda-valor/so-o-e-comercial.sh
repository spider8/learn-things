#!/bin/bash
file=$1
key=$2
value=$3
if ! grep -q "^$key = " "$file"; then
  echo "set-value.sh: key not found: $key" >&2
  exit 1
fi
sed -i '' "s|^$key = .*|$key = ${value//&/\\&}|" "$file"
