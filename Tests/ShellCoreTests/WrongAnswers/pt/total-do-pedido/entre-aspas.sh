#!/bin/bash
read -r quantity cents
total="$quantity * $cents"
echo "Total: $total centavos"
printf 'Em reais: R$ %d,%02d\n' $((total / 100)) $((total % 100))
