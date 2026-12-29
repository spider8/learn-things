#!/bin/bash
grade=$1
# At most three digits after the zeros: a number that is too big wraps around in arithmetic.
format='^0*[0-9]{1,3}$'
if [[ ! $grade =~ $format ]] || (( 10#$grade > 100 )); then
  echo "error: the grade must be an integer from 0 to 100" >&2
  exit 2
fi
grade=$((10#$grade))
if (( grade >= 70 )); then
  echo "passed"
elif (( grade >= 50 )); then
  echo "retake"
else
  echo "failed"
fi
