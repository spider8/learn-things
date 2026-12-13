#!/bin/bash
counter=0
next() {
  counter=$((counter + 1))
  echo "$counter"
}
a=$(next)
b=$(next)
next > /dev/null
echo "$a $b $counter"
