#!/bin/bash
# Lista "login: nome completo" das pessoas de usuarios.txt (uid de 500 a 599).
for linha in "$(cat usuarios.txt)"; do
  IFS=: read -r login uid gid nome resto <<< "$linha"
  if (( uid >= 500 && uid < 600 )); then
    echo "$login: $nome"
  fi
done
