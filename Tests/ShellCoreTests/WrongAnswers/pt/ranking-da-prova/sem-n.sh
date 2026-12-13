#!/bin/bash
sort -k4,4r -k1,1 notas.txt | cut -d' ' -f1,4
