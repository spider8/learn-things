#!/bin/bash
if [ $# -eq 0 ]; then
  echo "usage: $0 key" >&2
  exit 2
fi
grep "$1" server.conf | cut -d= -f2
