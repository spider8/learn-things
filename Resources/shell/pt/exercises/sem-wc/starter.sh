#!/bin/bash
# Conta as linhas de app.log do usuário do argumento.
usuario=$1
n=$(grep "user=$usuario " app.log | wc -l | tr -d ' ')
echo "$usuario: $n"
