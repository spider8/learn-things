#!/bin/bash
# Lists, in order, the users whose shell is the one in the argument (bash, zsh...), and how many.
shell=$1
cat users.txt | grep "/$shell\$" | cut -d: -f1 | sort
total=$(cat users.txt | grep -c "/$shell\$")
echo "total: $total"
