#!/bin/bash
awk -F, "\$2 ~ /$1\$/ { print \$3, \$4 }" sales.csv
