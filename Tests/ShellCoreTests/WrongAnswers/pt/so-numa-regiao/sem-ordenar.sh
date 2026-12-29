#!/bin/bash
produtos() { grep ",$1," vendas.csv | cut -d, -f3 | uniq; }
comm -23 <(produtos "$1") <(produtos "$2") 2>/dev/null
