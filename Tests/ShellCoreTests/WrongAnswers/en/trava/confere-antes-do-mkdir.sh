#!/bin/bash
if [ -d lock ]; then
  echo "already running" >&2
  exit 1
fi
mkdir lock
trap 'rmdir lock' EXIT
"$@"
