#!/bin/bash
# The products sold in region $1 and not sold in region $2, according to sales.csv.
products() { grep ",$1," sales.csv | cut -d, -f3 | sort -u; }
comm -23 <(products "$1") <(products "$2")
