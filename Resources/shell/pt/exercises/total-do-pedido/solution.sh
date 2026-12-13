#!/bin/bash
# Lê a quantidade e o preço unitário em centavos, separados por espaço,
# e mostra o total em centavos e em reais.
read -r quantidade centavos
total=$((quantidade * centavos))
echo "Total: $total centavos"
printf 'Em reais: R$ %d,%02d\n' $((total / 100)) $((total % 100))
