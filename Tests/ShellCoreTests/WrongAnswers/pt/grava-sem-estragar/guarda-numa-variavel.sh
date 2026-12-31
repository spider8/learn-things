#!/bin/bash
lines=$(sort "$1") || exit 1
printf '%s\n' "$lines" > "$1"
