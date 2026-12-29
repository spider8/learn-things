#!/bin/bash
pasta=$1
find "$pasta" -type d -name lixo -prune -o -type f | wc -l | tr -d ' '
