#!/bin/bash
pasta=$1
find "$pasta" -type f | grep -v lixo | wc -l | tr -d ' '
