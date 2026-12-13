#!/bin/bash
printf 'um\ndois\ntrês' > lista.txt
n=$(wc -l < lista.txt)
echo "linhas: $((n))"
