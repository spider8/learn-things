#!/bin/bash
# Conta as linhas de app.log com o nível do primeiro argumento.
level=$1
grep -i -c " $level " app.log
