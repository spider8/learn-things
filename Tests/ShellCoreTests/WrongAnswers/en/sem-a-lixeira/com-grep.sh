#!/bin/bash
folder=$1
find "$folder" -type f | grep -v trash | wc -l | tr -d ' '
