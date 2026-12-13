#!/bin/bash
# Lists "login: full name" for the people in users.txt (uid from 500 to 599).
while IFS=: read -r login uid gid name rest; do
  if (( uid >= 500 && uid < 600 )); then
    echo "$login: $name"
  fi
done < users.txt
