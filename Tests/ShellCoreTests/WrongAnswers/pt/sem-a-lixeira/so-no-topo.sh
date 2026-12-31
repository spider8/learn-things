#!/bin/bash
folder=$1
find "$folder" -path "$folder/trash" -prune -o -type f -print | wc -l | tr -d ' '
