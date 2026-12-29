#!/bin/bash
folder=$1
find "$folder" -type d -name trash -prune -o -type f | wc -l | tr -d ' '
