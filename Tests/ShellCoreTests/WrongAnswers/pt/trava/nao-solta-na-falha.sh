#!/bin/bash
set -e
if ! mkdir lock 2> /dev/null; then
  echo "já está rodando" >&2
  exit 1
fi
"$@"
rmdir lock
