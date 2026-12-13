#!/bin/bash
# Checks that each file in the arguments exists and keeps the result (the good
# lines and the complaints) in check.log. On screen, only the summary.
for file in "$@"; do
  if [ -e "$file" ]; then
    echo "ok: $file"
  else
    echo "missing: $file" >&2
  fi
done > check.log 2> check.log
echo "checked: $#"
