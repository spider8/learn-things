#!/bin/bash
[ $# -eq 0 ] && { echo "uso: $0 chave" >&2; exit 2; }
linha=$(grep "^$1 = " servidor.conf | head -n 1)
[ -z "$linha" ] && { echo "chave não encontrada: $1" >&2; exit 1; }
printf '%s\n' "${linha#* = }"
