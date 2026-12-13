#!/bin/bash
# Print the file given as argument in lowercase and without punctuation.
cat "$1" | tr -d '[:punct:]' | tr '[:upper:]' '[:lower:]'
