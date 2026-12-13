#!/bin/bash
n=$(tail -n 1 "$1" | wc -l | tr -d ' ')
echo "records: $n"
