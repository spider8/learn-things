#!/bin/bash
# Quantos arquivos de cada extensão há na pasta dada e nas subpastas.
find "$1" -type f -name '*.*' | sed 's/.*\.//' | tr '[:upper:]' '[:lower:]' | sort | uniq -c | sort -k1,1nr -k2,2
