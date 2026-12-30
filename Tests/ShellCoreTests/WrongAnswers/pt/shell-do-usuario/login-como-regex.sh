#!/bin/bash
shell_de() {
  local linha
  linha=$(grep "^$1:" usuarios.txt) || return 1
  echo "${linha##*:}"
}
[ $# -eq 0 ] && { echo "uso: $0 login..." >&2; exit 2; }
codigo=0
for login in "$@"; do
  if shell=$(shell_de "$login"); then
    echo "$login: $shell"
  else
    echo "usuário não encontrado: $login" >&2
    codigo=1
  fi
done
exit $codigo
