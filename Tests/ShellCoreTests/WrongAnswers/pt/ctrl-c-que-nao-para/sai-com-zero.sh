#!/bin/bash
trap 'rm -f partial.txt; exit' INT
for n in 1 2 3; do
  bash "step$n.sh" >> partial.txt
done
mv partial.txt report.txt
echo "pronto"
