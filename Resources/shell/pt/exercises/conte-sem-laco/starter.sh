#!/bin/bash
# Conta as linhas de app.log com o nível do primeiro argumento.
nivel=$1
n=0
while IFS= read -r linha; do
  case $linha in
    *" $nivel "*) n=$((n + 1)) ;;
  esac
done < app.log
echo "$n"
