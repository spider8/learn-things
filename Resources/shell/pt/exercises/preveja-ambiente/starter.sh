#!/bin/bash
cor=azul
export forma=lisa
bash -c 'echo "[$cor] [$forma]"; forma=curva'
cor=verde bash -c 'echo "[$cor]"'
echo "[$cor] [$forma]"
