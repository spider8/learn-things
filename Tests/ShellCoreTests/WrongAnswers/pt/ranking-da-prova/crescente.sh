#!/bin/bash
sort -n -k4,4 -k1,1 notas.txt | cut -d' ' -f1,4
