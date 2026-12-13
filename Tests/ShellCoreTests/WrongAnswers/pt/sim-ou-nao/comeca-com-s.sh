#!/bin/bash
IFS= read -r resposta
case $resposta in
  [sS]*)
    echo "confirmado"
    ;;
  [nN]*)
    echo "cancelado"
    exit 1
    ;;
  *)
    echo "responda s ou n" >&2
    exit 2
    ;;
esac
