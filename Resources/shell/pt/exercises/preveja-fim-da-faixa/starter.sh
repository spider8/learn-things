#!/bin/bash
# As linhas de 4 a 8, de dois jeitos.
seq 1 6 > numbers.txt
head -n 8 numbers.txt | tail -n 5 | paste -s -d' ' -
tail -n +4 numbers.txt | head -n 5 | paste -s -d' ' -
