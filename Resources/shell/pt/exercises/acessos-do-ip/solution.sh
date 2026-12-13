#!/bin/bash
# Imprime quantas linhas de access.log são do IP do argumento.
ip=$1
grep -cwF "$ip" access.log
