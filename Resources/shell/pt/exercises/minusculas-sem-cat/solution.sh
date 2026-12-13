#!/bin/bash
# Imprime o arquivo do argumento em minúsculas e sem pontuação.
tr -d '[:punct:]' < "$1" | tr '[:upper:]' '[:lower:]'
