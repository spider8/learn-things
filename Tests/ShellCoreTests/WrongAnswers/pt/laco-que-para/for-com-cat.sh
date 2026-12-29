#!/bin/bash
for maquina in $(cat maquinas.txt); do
  bash consulta.sh "$maquina"
done
