#!/bin/bash
grep "/$1\$" usuarios.txt | cut -d: -f1 | paste -d, -
