#!/bin/bash
shopt -s nullglob
count() { echo "$#"; }
cd "$1"
echo "visible: $(count *)"
echo "hidden: $(count .*)"
