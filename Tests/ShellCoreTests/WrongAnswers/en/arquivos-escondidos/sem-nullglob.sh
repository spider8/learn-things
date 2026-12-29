#!/bin/bash
count() { echo "$#"; }
cd "$1"
echo "visible: $(count *)"
echo "hidden: $(count .[!.]*)"
