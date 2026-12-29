#!/bin/bash
pasta=$1
find "$pasta" -path "$pasta/lixo" -prune -o -type f -print | wc -l | tr -d ' '
