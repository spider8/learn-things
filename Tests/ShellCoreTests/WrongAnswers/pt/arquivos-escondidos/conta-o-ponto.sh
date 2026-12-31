#!/bin/bash
shopt -s nullglob
count() { echo "$#"; }
cd "$1"
echo "visíveis: $(count *)"
echo "ocultos: $(count .*)"
