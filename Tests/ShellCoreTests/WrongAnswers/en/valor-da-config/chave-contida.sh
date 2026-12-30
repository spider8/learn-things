#!/bin/bash
if [ $# -eq 0 ]; then
  echo "usage: $0 key" >&2
  exit 2
fi
while read -r key sign value; do
  case $key in
    '#'* | '') continue ;;
  esac
  if [[ "$1" == *"$key"* ]]; then
    echo "$value"
    exit 0
  fi
done < server.conf
echo "key not found: $1" >&2
exit 1
