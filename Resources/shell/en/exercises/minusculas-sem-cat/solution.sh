#!/bin/bash
# Print the file given as argument in lowercase and without punctuation.
tr -d '[:punct:]' < "$1" | tr '[:upper:]' '[:lower:]'
