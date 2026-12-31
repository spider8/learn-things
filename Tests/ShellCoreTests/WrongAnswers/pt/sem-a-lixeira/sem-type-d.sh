#!/bin/bash
folder=$1
find "$folder" -name trash -prune -o -type f -print | wc -l | tr -d ' '
