#!/bin/bash
# Report on a sales CSV. One region per line, then one sale per line.
csv=$1
echo "Regions, from the most sales to the fewest:"
tail -n +2 "$csv" | cut -d, -f2 | sort | uniq -c | sort -k1,1nr -k2,2 | awk '{ print $2 }'
echo "Sales of each product, from the largest quantity to the smallest:"
tail -n +2 "$csv" | cut -d, -f3,4 | sort -t, -k1,1 -k2,2nr
