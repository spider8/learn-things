#!/bin/bash
contador=0
proximo() {
  contador=$((contador + 1))
  echo "$contador"
}
a=$(proximo)
b=$(proximo)
proximo > /dev/null
echo "$a $b $contador"
