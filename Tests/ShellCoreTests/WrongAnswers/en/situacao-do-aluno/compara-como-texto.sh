#!/bin/bash
grade=$1
format='^[0-9]+$'
if [[ ! $grade =~ $format ]] || [[ $grade > 100 ]]; then
  echo "error: the grade must be an integer from 0 to 100" >&2
  exit 2
fi
if [[ $grade > 69 ]]; then
  echo "passed"
elif [[ $grade > 49 ]]; then
  echo "retake"
else
  echo "failed"
fi
