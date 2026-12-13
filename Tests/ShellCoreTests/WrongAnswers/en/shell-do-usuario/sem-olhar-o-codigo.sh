#!/bin/bash
shell_of() {
  local login shell
  while IFS=: read -r login _ _ _ _ shell; do
    if [ "$login" = "$1" ]; then
      echo "$shell"
      return 0
    fi
  done < users.txt
  return 1
}

if [ $# -eq 0 ]; then
  echo "usage: $0 login..." >&2
  exit 2
fi
for login in "$@"; do
  shell=$(shell_of "$login")
  echo "$login: $shell"
done
