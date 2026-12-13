#!/bin/bash
a=10
b=9
if [[ $a < $b ]]; then echo "texto: $a vem antes"; fi
if (( a < b )); then echo "número: $a é menor"; fi
if [[ $a == 1* ]]; then echo "padrão: começa com 1"; fi
