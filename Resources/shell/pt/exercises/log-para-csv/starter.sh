#!/bin/bash
# As linhas com usuário do log, em CSV: hora,usuario,acao,ms
echo "hora,usuario,acao,ms"
while read -r data hora nivel usuario acao tempo resto; do
  case $usuario in
    user=*) ;;
    *) continue ;;
  esac
  tempo=${tempo#took=}
  printf '%s,%s,%s,%s\n' "$hora" "${usuario#user=}" "${acao#action=}" "${tempo%ms}"
done < "$1"
