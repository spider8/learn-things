#!/bin/bash
# Os arquivos de exemplo do curso estão na pasta: experimente ls, grep, sort…
name=${1:-mundo}
echo "Olá, $name!"
files=(*)
echo "Esta pasta tem ${#files[@]} arquivos, contando este script."
