#!/bin/bash
# Apaga os arquivos .tmp dentro da pasta dada, em qualquer subpasta.
find "$1" -type f -name '*.tmp' | xargs rm
