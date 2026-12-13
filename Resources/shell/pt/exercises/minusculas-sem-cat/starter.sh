#!/bin/bash
# Imprime o arquivo do argumento em minúsculas e sem pontuação.
cat "$1" | tr -d '[:punct:]' | tr '[:upper:]' '[:lower:]'
