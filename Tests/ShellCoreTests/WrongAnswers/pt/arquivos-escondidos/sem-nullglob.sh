#!/bin/bash
count() { echo "$#"; }
cd "$1"
echo "visíveis: $(count *)"
echo "ocultos: $(count .[!.]*)"
