#!/bin/bash
set -e
tmp=$(mktemp "$1.XXXXXX")
trap 'rm -f "$tmp"' EXIT
sort "$1" > "$tmp"
mv "$tmp" "$1"
