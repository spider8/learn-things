#!/bin/bash
shell_de() {
  local login shell
  while IFS=: read -r login _ _ _ _ shell; do
    if [[ "$1" == *"$login"* ]]; then
      echo "$shell"
      return 0
    fi
  done < usuarios.txt
  return 1
}

if [ $# -eq 0 ]; then
  echo "uso: $0 login..." >&2
  exit 2
fi
status=0
for login in "$@"; do
  if shell=$(shell_de "$login"); then
    echo "$login: $shell"
  else
    echo "usuário não encontrado: $login" >&2
    status=1
  fi
done
exit "$status"
