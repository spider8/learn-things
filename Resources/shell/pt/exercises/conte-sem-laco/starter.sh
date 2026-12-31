#!/bin/bash
# Conta as linhas de app.log com o nível do primeiro argumento.
level=$1
n=0
while IFS= read -r line; do
  case $line in
    *" $level "*) n=$((n + 1)) ;;
  esac
done < app.log
echo "$n"
