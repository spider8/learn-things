#!/bin/bash
[ $# -eq 0 ] && { echo "uso: $0 login..." >&2; exit 2; }
codigo=0
for login in "$@"; do
  shell=$(awk -F: -v l="$login" '$1 == l { print $NF }' usuarios.txt)
  if [ -n "$shell" ]; then
    echo "$login: $shell"
  else
    echo "usuário não encontrado: $login" >&2
    codigo=1
  fi
done
exit $codigo
