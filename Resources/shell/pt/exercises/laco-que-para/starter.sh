#!/bin/bash
while IFS= read -r machine; do
  bash check.sh "$machine"
done < machines.txt
