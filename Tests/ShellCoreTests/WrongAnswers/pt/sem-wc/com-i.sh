#!/bin/bash
# Conta as linhas de app.log do usuário do argumento.
usuario=$1
n=$(grep -i -c "user=$usuario " app.log)
echo "$usuario: $n"
