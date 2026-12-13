#!/bin/bash
# Print on one line, comma-separated, the logins that use the shell given as argument.
grep "/$1\$" users.txt | cut -d: -f1 | paste -s -d, -
