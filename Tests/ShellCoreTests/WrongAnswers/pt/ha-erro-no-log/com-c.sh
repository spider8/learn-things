#!/bin/bash
level=$1
if grep -c "$level" app.log; then
  echo "app.log tem $level"
else
  echo "app.log não tem $level"
fi
