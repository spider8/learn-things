#!/bin/bash
tmp=$(mktemp "$1.XXXXXX")
sort "$1" > "$tmp" && mv "$tmp" "$1"
