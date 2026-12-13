#!/bin/bash
# Imprime a extensão de cada caminho da entrada, um por linha.
rev | cut -d. -f1 | rev
