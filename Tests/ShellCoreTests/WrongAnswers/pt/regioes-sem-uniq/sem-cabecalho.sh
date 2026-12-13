#!/bin/bash
arquivo=${1:-vendas.csv}
cut -d, -f2 "$arquivo" | sort -u
