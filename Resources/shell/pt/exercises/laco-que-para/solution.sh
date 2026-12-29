#!/bin/bash
while IFS= read -r maquina; do
  bash consulta.sh "$maquina" < /dev/null
done < maquinas.txt
