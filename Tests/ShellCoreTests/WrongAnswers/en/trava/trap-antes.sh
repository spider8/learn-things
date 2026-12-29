#!/bin/bash
trap 'rmdir lock 2> /dev/null' EXIT
if ! mkdir lock 2> /dev/null; then
  echo "already running" >&2
  exit 1
fi
"$@"
