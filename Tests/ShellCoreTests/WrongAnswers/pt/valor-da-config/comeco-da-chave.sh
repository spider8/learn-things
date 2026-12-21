#!/bin/bash
if [ $# -eq 0 ]; then
  echo "uso: $0" >&2
  exit 2
fi
grep "^$1" servidor.conf | sed 's/^[^=]*= //' | grep . || {
  echo "chave não encontrada: $1" >&2
  exit 1
}
