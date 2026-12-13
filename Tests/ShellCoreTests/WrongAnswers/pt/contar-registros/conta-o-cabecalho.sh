#!/bin/bash
n=$(wc -l < "$1" | tr -d ' ')
echo "registros: $n"
