#!/bin/bash
shopt -s nullglob
contar() { echo "$#"; }
cd "$1"
echo "visíveis: $(contar *)"
echo "ocultos: $(contar .*)"
