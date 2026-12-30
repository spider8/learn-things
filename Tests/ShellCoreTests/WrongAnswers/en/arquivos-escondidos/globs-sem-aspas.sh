#!/bin/bash
shopt -s nullglob
v=($1/*)
o=($1/.[!.]* $1/..?*)
echo "visible: ${#v[@]}"
echo "hidden: ${#o[@]}"
