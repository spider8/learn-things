#!/bin/bash
nivel=$1
if grep -c "$nivel" app.log; then
  echo "app.log tem $nivel"
else
  echo "app.log não tem $nivel"
fi
