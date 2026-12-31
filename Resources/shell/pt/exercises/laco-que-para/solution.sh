#!/bin/bash
while IFS= read -r machine; do
  bash check.sh "$machine" < /dev/null
done < machines.txt
