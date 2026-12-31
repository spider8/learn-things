#!/bin/bash
# Lista "login: nome completo" das pessoas de users.txt (uid de 500 a 599).
for line in "$(cat users.txt)"; do
  IFS=: read -r login uid gid name rest <<< "$line"
  if (( uid >= 500 && uid < 600 )); then
    echo "$login: $name"
  fi
done
