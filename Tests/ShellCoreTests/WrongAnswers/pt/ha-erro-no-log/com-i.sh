#!/bin/bash
# Diz se o nível do argumento (INFO, WARN, ERROR...) aparece em app.log.
level=$1
if grep -i -q "$level" app.log; then
  echo "app.log tem $level"
else
  echo "app.log não tem $level"
fi
