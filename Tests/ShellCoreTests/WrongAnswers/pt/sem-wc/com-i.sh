#!/bin/bash
# Conta as linhas de app.log do usuário do argumento.
user=$1
n=$(grep -i -c "user=$user " app.log)
echo "$user: $n"
