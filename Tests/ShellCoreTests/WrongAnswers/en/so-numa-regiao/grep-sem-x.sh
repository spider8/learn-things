#!/bin/bash
grep ",$1," sales.csv | cut -d, -f3 | sort -u | grep -vF -f <(grep ",$2," sales.csv | cut -d, -f3)
