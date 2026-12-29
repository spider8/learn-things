#!/bin/bash
pasta=$1
find "$pasta" -name lixo -prune -o -type f -print | wc -l | tr -d ' '
