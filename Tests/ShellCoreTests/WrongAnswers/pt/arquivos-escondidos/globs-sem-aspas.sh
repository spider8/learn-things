#!/bin/bash
shopt -s nullglob
v=($1/*)
o=($1/.[!.]* $1/..?*)
echo "visíveis: ${#v[@]}"
echo "ocultos: ${#o[@]}"
