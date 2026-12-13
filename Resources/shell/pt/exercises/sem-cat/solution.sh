#!/bin/bash
# Lista, em ordem, os usuários cujo shell é o do argumento (bash, zsh...), e quantos são.
shell=$1
grep "/$shell\$" usuarios.txt | cut -d: -f1 | sort
total=$(grep -c "/$shell\$" usuarios.txt)
echo "total: $total"
