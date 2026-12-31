#!/bin/bash
# Lista, em ordem, os usuários cujo shell é o do argumento (bash, zsh...), e quantos são.
shell=$1
cat users.txt | grep "/$shell\$" | cut -d: -f1 | sort
total=$(cat users.txt | grep -c "/$shell\$")
echo "total: $total"
