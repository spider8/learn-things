#!/bin/bash
grade=$1
if [ "$grade" -ge 70 ]; then
  echo "passed"
elif [ "$grade" -ge 50 ]; then
  echo "retake"
else
  echo "failed"
fi
