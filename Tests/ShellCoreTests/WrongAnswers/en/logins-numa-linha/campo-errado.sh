#!/bin/bash
grep "/$1\$" users.txt | cut -d: -f4 | paste -s -d, -
