#!/bin/bash
file=$1
key=$2
value=$3
sed -i '' "s|^$key = .*|$key = $value|" "$file"
