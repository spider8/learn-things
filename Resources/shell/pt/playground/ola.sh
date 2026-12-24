#!/bin/bash
# Os arquivos de exemplo do curso estão na pasta: experimente ls, grep, sort…
nome=${1:-mundo}
echo "Olá, $nome!"
arquivos=(*)
echo "Esta pasta tem ${#arquivos[@]} arquivos, contando este script."
