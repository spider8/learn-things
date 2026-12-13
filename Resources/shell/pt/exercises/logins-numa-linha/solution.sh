#!/bin/bash
# Imprime numa linha, com vírgulas, os logins que usam o shell do argumento.
grep "/$1\$" usuarios.txt | cut -d: -f1 | paste -s -d, -
