#!/bin/bash
for caminho in "$@"; do
  nome=${caminho##*/}
  case $nome in
    *.*) echo "$nome" | rev | grep -o '\..*' | rev | grep -o '.*[^.]' ;;
    *) echo "$nome" ;;
  esac
done
