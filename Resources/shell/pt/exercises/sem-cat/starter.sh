#!/bin/bash
# Lista, em ordem, os usuários cujo shell é o do argumento (bash, zsh...), e quantos são.
shell=$1
cat usuarios.txt | grep "/$shell\$" | cut -d: -f1 | sort
total=$(cat usuarios.txt | grep -c "/$shell\$")
echo "total: $total"
