#!/bin/bash
# Lists, in order, the users whose shell is the one in the argument (bash, zsh...), and how many.
shell=$1
grep "/$shell\$" users.txt | cut -d: -f1 | sort
total=$(grep -c "/$shell\$" users.txt)
echo "total: $total"
