#!/bin/bash
color=azul
export shape=lisa
bash -c 'echo "[$color] [$shape]"; shape=curva'
color=verde bash -c 'echo "[$color]"'
echo "[$color] [$shape]"
