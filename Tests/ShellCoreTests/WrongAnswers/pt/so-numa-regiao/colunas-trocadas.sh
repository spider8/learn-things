#!/bin/bash
products() { grep ",$1," sales.csv | cut -d, -f3 | sort -u; }
comm -13 <(products "$1") <(products "$2")
