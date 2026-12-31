#!/bin/bash
# Conta as linhas de app.log do usuário do argumento.
user=$1
n=$(grep "user=$user " app.log | wc -l | tr -d ' ')
echo "$user: $n"
