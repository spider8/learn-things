#!/bin/bash
color=blue
export shape=smooth
bash -c 'echo "[$color] [$shape]"; shape=curved'
color=green bash -c 'echo "[$color]"'
echo "[$color] [$shape]"
