#!/bin/bash
# Print the database block: from the "# Database" line to the first
# blank line after it.
inside=0
while IFS= read -r line; do
  if [ "$line" = "# Database" ]; then
    inside=1
  fi
  if [ "$inside" -eq 1 ]; then
    printf '%s\n' "$line"
    if [ -z "$line" ]; then
      inside=0
    fi
  fi
done < "$1"
