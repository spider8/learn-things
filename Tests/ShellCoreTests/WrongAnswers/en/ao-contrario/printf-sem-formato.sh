#!/bin/bash
args=("$@")
for (( i = ${#args[@]} - 1; i >= 0; i-- )); do
  printf "${args[$i]}\n"
done
