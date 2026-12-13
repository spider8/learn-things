#!/bin/bash
file=backup.2026.tar.gz
echo "${file%.*} ${file%%.*} ${file#*.}"
