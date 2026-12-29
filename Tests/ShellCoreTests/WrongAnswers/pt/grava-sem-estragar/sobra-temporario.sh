#!/bin/bash
temporario=$(mktemp "$1.XXXXXX")
sort "$1" > "$temporario" && mv "$temporario" "$1"
