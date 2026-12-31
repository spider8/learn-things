#!/bin/bash
# Lista "login: nome completo" das pessoas de users.txt (uid de 500 a 599).
while IFS=: read -r login uid gid name rest; do
  if (( uid >= 500 && uid < 600 )); then
    echo "$login: $name"
  fi
done < users.txt
