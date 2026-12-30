#!/bin/bash
cut -d: -f6 "$1" | sort -u | while read -r shell; do
  echo "$shell: $(grep "$shell\$" "$1" | cut -d: -f1 | sort | paste -s -d, -)"
done
