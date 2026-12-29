#!/bin/bash
shopt -s nullglob
contar() { echo "$#"; }
cd "$1"
echo "visíveis: $(contar *)"
# O .[!.]* pula o . e o ..; o ..?* pega um nome que comece com dois pontos.
echo "ocultos: $(contar .[!.]* ..?*)"
