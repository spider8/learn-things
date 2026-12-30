#!/bin/bash
grep ",$1," vendas.csv | cut -d, -f3 | sort -u | grep -vF -f <(grep ",$2," vendas.csv | cut -d, -f3)
