#!/bin/bash
linhas=$(sort "$1") || exit 1
printf '%s\n' "$linhas" > "$1"
