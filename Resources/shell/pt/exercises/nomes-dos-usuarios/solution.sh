#!/bin/bash
# Lista "login: nome completo" das pessoas de usuarios.txt (uid de 500 a 599).
while IFS=: read -r login uid gid nome resto; do
  if (( uid >= 500 && uid < 600 )); then
    echo "$login: $nome"
  fi
done < usuarios.txt
