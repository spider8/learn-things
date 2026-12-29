#!/bin/bash
# Relatório de um CSV de vendas. Uma região por linha, e uma venda por linha.
csv=$1
echo "Regiões, da que tem mais vendas para a que tem menos:"
tail -n +2 "$csv" | cut -d, -f2 | uniq -c | sort -k1,1nr -k2,2 | cut -d' ' -f5
echo "Vendas de cada produto, da maior quantidade para a menor:"
tail -n +2 "$csv" | cut -d, -f3,4 | sort -t, -k1 -k2,2nr
