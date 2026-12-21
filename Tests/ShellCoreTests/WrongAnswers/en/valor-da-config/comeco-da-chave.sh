#!/bin/bash
if [ $# -eq 0 ]; then
  echo "usage: $0" >&2
  exit 2
fi
grep "^$1" server.conf | sed 's/^[^=]*= //' | grep . || {
  echo "key not found: $1" >&2
  exit 1
}
