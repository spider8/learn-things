#!/bin/bash
products() { grep ",$1," sales.csv | cut -d, -f3 | sort; }
comm -23 <(products "$1") <(products "$2")
