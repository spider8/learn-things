#!/bin/bash
# The course's sample files are in the folder: try ls, grep, sort…
name=${1:-world}
echo "Hello, $name!"
files=(*)
echo "This folder has ${#files[@]} files, counting this script."
