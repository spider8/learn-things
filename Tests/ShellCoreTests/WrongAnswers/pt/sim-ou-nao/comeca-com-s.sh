#!/bin/bash
IFS= read -r answer
case $answer in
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
