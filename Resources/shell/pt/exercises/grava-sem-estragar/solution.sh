#!/bin/bash
set -e
temporario=$(mktemp "$1.XXXXXX")
trap 'rm -f "$temporario"' EXIT
sort "$1" > "$temporario"
mv "$temporario" "$1"
