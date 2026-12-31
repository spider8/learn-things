#!/bin/bash
# Lista, em ordem, os usuários cujo shell é o do argumento (bash, zsh...), e quantos são.
shell=$1
grep "/$shell\$" users.txt | cut -d: -f1 | sort
total=$(grep -c "/$shell\$" users.txt)
echo "total: $total"
