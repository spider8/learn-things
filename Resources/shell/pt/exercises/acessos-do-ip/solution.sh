#!/bin/bash
# Imprime quantas linhas de access.log são do IP do argumento.
ip=$1
cut -d' ' -f1 access.log | grep -cxF "$ip"
