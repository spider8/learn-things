#!/bin/bash
# How many files there are in $1, outside any folder called trash.
folder=$1
find "$folder" -type d -name trash -prune -o -type f -print | wc -l | tr -d ' '
