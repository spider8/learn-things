#!/bin/bash
for path in "$@"; do
  name=${path##*/}
  case $name in
    *.*) echo "$name" | rev | grep -o '\..*' | rev | grep -o '.*[^.]' ;;
    *) echo "$name" ;;
  esac
done
