#!/bin/bash
sort -rn -k4,4 -k1,1 notas.txt | cut -d' ' -f1,4
