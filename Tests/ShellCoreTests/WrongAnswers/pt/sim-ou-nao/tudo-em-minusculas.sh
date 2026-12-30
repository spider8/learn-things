#!/bin/bash
IFS= read -r resposta
case $(echo "$resposta" | tr '[:upper:]' '[:lower:]') in
  s | sim) echo "confirmado" ;;
  n | não) echo "cancelado"; exit 1 ;;
  *) echo "responda s ou n" >&2; exit 2 ;;
esac
