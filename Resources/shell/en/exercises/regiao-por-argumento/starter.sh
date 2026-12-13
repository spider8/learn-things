#!/bin/bash
# Product and quantity of the sales in the region given as argument.
awk -F, '$2 == "$1" { print $3, $4 }' sales.csv
