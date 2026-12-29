#!/bin/bash
for machine in $(cat machines.txt); do
  bash check.sh "$machine"
done
