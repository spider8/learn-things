#!/bin/bash
while IFS= read -r maquina || [ -n "$maquina" ]; do
  bash consulta.sh "$maquina"
done < maquinas.txt
