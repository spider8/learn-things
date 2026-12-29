#!/bin/bash
while IFS= read -r machine || [ -n "$machine" ]; do
  bash check.sh "$machine"
done < machines.txt
