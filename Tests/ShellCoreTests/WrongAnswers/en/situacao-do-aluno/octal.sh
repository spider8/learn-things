#!/bin/bash
grade=$1
format='^[0-9]+$'
if [[ ! $grade =~ $format ]] || (( grade > 100 )); then
  echo "error: the grade must be an integer from 0 to 100" >&2
  exit 2
fi
if (( grade >= 70 )); then
  echo "passed"
elif (( grade >= 50 )); then
  echo "retake"
else
  echo "failed"
fi
