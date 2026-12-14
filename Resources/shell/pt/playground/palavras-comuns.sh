#!/bin/bash
# Uma palavra por linha, em minúsculas, contadas e em ordem de contagem.
tr -cs '[:alpha:]' '\n' < poema.txt |
  tr '[:upper:]' '[:lower:]' |
  sort | uniq -c | sort -rn | head -5
