#!/bin/bash
level=$1
if grep -c "$level" app.log; then
  echo "app.log has $level"
else
  echo "app.log has no $level"
fi
