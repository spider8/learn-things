#!/bin/bash
# Count the records in the CSV given as argument, without the header.
n=$(tail -n +2 "$1" | wc -l | tr -d ' ')
echo "records: $n"
