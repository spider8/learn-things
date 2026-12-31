#!/bin/bash
[ $# -eq 0 ] && { echo "uso: $0 login..." >&2; exit 2; }
code=0
for login in "$@"; do
  shell=$(awk -F: -v l="$login" '$1 == l { print $NF }' users.txt)
  if [ -n "$shell" ]; then
    echo "$login: $shell"
  else
    echo "usuário não encontrado: $login" >&2
    code=1
  fi
done
exit $code
