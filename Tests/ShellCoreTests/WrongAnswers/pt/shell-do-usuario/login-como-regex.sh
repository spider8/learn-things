#!/bin/bash
shell_of() {
  local line
  line=$(grep "^$1:" users.txt) || return 1
  echo "${line##*:}"
}
[ $# -eq 0 ] && { echo "uso: $0 login..." >&2; exit 2; }
code=0
for login in "$@"; do
  if shell=$(shell_of "$login"); then
    echo "$login: $shell"
  else
    echo "usuário não encontrado: $login" >&2
    code=1
  fi
done
exit $code
