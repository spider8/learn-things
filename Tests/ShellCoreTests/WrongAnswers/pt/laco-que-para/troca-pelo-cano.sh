#!/bin/bash
cat maquinas.txt | while IFS= read -r maquina; do
  bash consulta.sh "$maquina"
done
