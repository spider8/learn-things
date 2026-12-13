#!/bin/bash
nivel=$1
if [ grep -q "$nivel" app.log ]; then
  echo "app.log tem $nivel"
else
  echo "app.log não tem $nivel"
fi
