#!/bin/bash
# Counts the lines of app.log with the level in the first argument.
level=$1
n=0
while IFS= read -r line; do
  case $line in
    *" $level "*) n=$((n + 1)) ;;
  esac
done < app.log
echo "$n"
