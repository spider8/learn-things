#!/bin/bash
IFS= read -r answer
case $answer in
  s | S | sim | Sim)
    echo "confirmado"
    ;;
  n | N | não | Não)
    echo "cancelado"
    exit 1
    ;;
  *)
    echo "responda s ou n" >&2
    exit 2
    ;;
esac
