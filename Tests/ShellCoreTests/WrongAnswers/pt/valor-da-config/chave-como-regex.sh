#!/bin/bash
[ $# -eq 0 ] && { echo "uso: $0 chave" >&2; exit 2; }
line=$(grep "^$1 = " server.conf | head -n 1)
[ -z "$line" ] && { echo "chave não encontrada: $1" >&2; exit 1; }
printf '%s\n' "${line#* = }"
