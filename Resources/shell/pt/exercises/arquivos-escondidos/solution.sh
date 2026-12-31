#!/bin/bash
shopt -s nullglob
count() { echo "$#"; }
cd "$1"
echo "visíveis: $(count *)"
# O .[!.]* pula o . e o ..; o ..?* pega um nome que comece com dois pontos.
echo "ocultos: $(count .[!.]* ..?*)"
