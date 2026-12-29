#!/bin/bash
while IFS= read -r maquina; do
  bash consulta.sh "$maquina"
done < maquinas.txt
