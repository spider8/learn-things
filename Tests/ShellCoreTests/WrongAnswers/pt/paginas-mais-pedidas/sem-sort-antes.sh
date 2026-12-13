#!/bin/bash
n=$1
cut -d' ' -f7 access.log | uniq -c | sort -k1,1nr -k2,2 | head -n "$n"
