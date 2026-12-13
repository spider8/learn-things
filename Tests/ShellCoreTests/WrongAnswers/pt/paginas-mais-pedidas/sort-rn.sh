#!/bin/bash
n=$1
cut -d' ' -f7 access.log | sort | uniq -c | sort -rn | head -n "$n"
