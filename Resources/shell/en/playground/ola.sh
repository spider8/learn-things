#!/bin/bash
# The course's sample files are in the folder: try ls, grep, sort…
name=${1:-world}
echo "Hello, $name!"
echo "This folder has $(ls | wc -l | tr -d ' ') files."
