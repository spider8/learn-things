#!/bin/bash
# Prints the name in each path, without the folder and without the last extension.
for path in "$@"; do
  name=${path##*/}
  printf "${name%.*}""\n"
done
