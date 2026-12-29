#!/bin/bash
produtos() { grep "$1" vendas.csv | cut -d, -f3 | sort -u; }
comm -23 <(produtos "$1") <(produtos "$2")
