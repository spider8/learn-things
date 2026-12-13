#!/bin/bash
grep "/$1\$" usuarios.txt | cut -d: -f4 | paste -s -d, -
