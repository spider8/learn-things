#!/bin/bash
# Confere se cada arquivo dos argumentos existe e guarda o resultado (as linhas
# boas e as queixas) em check.log. Na tela, só o resumo.
for file in "$@"; do
  if [ -e "$file" ]; then
    echo "ok: $file"
  else
    echo "falta: $file" >&2
  fi
done > check.log 2> check.log
echo "conferidos: $#"
