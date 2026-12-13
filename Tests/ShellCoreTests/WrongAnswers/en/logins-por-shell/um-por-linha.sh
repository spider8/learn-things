#!/bin/bash
sort -t: -k7,7 -k1,1 "$1" | awk -F: '{ print $NF ": " $1 }'
