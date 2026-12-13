#!/bin/bash
# Product and quantity of the sales in the region given as argument.
awk -F, -v region="$1" '$2 == region { print $3, $4 }' sales.csv
