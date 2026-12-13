#!/bin/bash
arquivo=backup.2026.tar.gz
echo "${arquivo%.*} ${arquivo%%.*} ${arquivo#*.}"
