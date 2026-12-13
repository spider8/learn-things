#!/bin/bash
a=10
b=9
if [[ $a < $b ]]; then echo "text: $a comes first"; fi
if (( a < b )); then echo "number: $a is smaller"; fi
if [[ $a == 1* ]]; then echo "pattern: starts with 1"; fi
