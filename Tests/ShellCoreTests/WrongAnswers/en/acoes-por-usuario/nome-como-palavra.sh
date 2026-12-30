#!/bin/bash
grep -oE 'user=\w+' "$1" | cut -d= -f2 | sort | uniq -c | awk '{ print $2, $1 }'
