#!/bin/bash
[ $# -eq 0 ] && { echo "usage: $0 key" >&2; exit 2; }
line=$(grep "^$1 = " server.conf | head -n 1)
[ -z "$line" ] && { echo "key not found: $1" >&2; exit 1; }
printf '%s\n' "${line#* = }"
