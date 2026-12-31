#!/bin/bash
level=$1
if [ grep -q "$level" app.log ]; then
  echo "app.log tem $level"
else
  echo "app.log não tem $level"
fi
