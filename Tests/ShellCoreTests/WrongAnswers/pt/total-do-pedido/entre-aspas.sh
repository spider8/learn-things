#!/bin/bash
read -r quantidade centavos
total="$quantidade * $centavos"
echo "Total: $total centavos"
printf 'Em reais: R$ %d,%02d\n' $((total / 100)) $((total % 100))
