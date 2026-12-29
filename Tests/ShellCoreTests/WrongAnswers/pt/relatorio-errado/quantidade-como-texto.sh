#!/bin/bash
csv=$1
echo "Regiões, da que tem mais vendas para a que tem menos:"
tail -n +2 "$csv" | cut -d, -f2 | sort | uniq -c | sort -k1,1nr -k2,2 | awk '{ print $2 }'
echo "Vendas de cada produto, da maior quantidade para a menor:"
tail -n +2 "$csv" | cut -d, -f3,4 | sort -t, -k1,1 -k2,2r
