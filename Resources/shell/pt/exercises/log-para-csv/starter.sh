#!/bin/bash
# As linhas com usuário do log, em CSV: time,user,action,ms
echo "time,user,action,ms"
while read -r date time level user action took rest; do
  case $user in
    user=*) ;;
    *) continue ;;
  esac
  took=${took#took=}
  printf '%s,%s,%s,%s\n' "$time" "${user#user=}" "${action#action=}" "${took%ms}"
done < "$1"
