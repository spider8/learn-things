#!/bin/bash
printf 'one\ntwo\nthree' > list.txt
n=$(wc -l < list.txt)
echo "lines: $((n))"
