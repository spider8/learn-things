#!/bin/bash
shopt -s nullglob
count() { echo "$#"; }
cd "$1"
echo "visible: $(count *)"
# .[!.]* skips . and ..; ..?* takes a name that starts with two dots.
echo "hidden: $(count .[!.]* ..?*)"
