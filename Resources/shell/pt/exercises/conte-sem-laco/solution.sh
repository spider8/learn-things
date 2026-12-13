#!/bin/bash
# Conta as linhas de app.log com o nível do primeiro argumento.
nivel=$1
grep -c " $nivel " app.log
