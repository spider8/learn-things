#!/bin/bash
# Lists "login: full name" for the people in users.txt (uid from 500 to 599).
for line in "$(cat users.txt)"; do
  IFS=: read -r login uid gid name rest <<< "$line"
  if (( uid >= 500 && uid < 600 )); then
    echo "$login: $name"
  fi
done
