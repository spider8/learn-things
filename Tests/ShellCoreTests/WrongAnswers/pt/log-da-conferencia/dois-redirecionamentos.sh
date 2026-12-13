#!/bin/bash
# Confere se cada arquivo dos argumentos existe e guarda o resultado (as linhas
# boas e as queixas) em conferencia.log. Na tela, só o resumo.
for arquivo in "$@"; do
  if [ -e "$arquivo" ]; then
    echo "ok: $arquivo"
  else
    echo "falta: $arquivo" >&2
  fi
done > conferencia.log 2> conferencia.log
echo "conferidos: $#"
