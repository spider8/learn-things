#!/bin/bash
set -e
if ! mkdir lock 2> /dev/null; then
  echo "already running" >&2
  exit 1
fi
"$@"
rmdir lock
