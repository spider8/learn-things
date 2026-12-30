#!/bin/bash
# Say whether the level given as argument (INFO, WARN, ERROR...) shows up in app.log.
level=$1
if grep -i -q "$level" app.log; then
  echo "app.log has $level"
else
  echo "app.log has no $level"
fi
