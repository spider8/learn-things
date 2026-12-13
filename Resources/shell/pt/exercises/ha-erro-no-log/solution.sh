#!/bin/bash
# Diz se o nível do argumento (INFO, WARN, ERROR...) aparece em app.log.
nivel=$1
if grep -q "$nivel" app.log; then
  echo "app.log tem $nivel"
else
  echo "app.log não tem $nivel"
fi
