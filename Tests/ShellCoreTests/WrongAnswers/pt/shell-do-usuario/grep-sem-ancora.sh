#!/bin/bash
shell_of() {
  grep "$1" users.txt | cut -d: -f6
}

if [ $# -eq 0 ]; then
  echo "uso: $0 login..." >&2
  exit 2
fi
status=0
for login in "$@"; do
  if shell=$(shell_of "$login"); then
    echo "$login: $shell"
  else
    echo "usuário não encontrado: $login" >&2
    status=1
  fi
done
exit "$status"
