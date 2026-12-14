#!/bin/bash
# One word per line, lowercase, counted and sorted by count.
tr -cs '[:alpha:]' '\n' < poem.txt |
  tr '[:upper:]' '[:lower:]' |
  sort | uniq -c | sort -rn | head -5
