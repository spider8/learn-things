#!/bin/bash
# Conta os registros do CSV do argumento, sem o cabeçalho.
n=$(tail -n +2 "$1" | wc -l | tr -d ' ')
echo "registros: $n"
