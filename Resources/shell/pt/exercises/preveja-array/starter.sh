#!/bin/bash
nomes=("Ana Souza" Bruno)
nomes+=(Carla)
contar() { echo "$#"; }
echo "$(contar "${nomes[@]}") $(contar ${nomes[@]}) $(contar "${nomes[*]}") ${#nomes}"
