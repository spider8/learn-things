#!/bin/bash
contar() { echo "$#"; }
cd "$1"
echo "visíveis: $(contar *)"
echo "ocultos: $(contar .[!.]*)"
