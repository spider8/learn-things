#!/bin/bash
products() { grep ",$1," sales.csv | cut -d, -f3 | uniq; }
comm -23 <(products "$1") <(products "$2") 2>/dev/null
