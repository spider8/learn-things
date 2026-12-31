#!/bin/bash
printf 'um\ndois\ntrês' > list.txt
n=$(wc -l < list.txt)
echo "linhas: $((n))"
