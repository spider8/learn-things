#!/bin/bash
cat machines.txt | while IFS= read -r machine; do
  bash check.sh "$machine"
done
