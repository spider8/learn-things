#!/bin/bash
level=fora
change() { level=mudado; }
try_it() {
  local level=inside
  change
  echo "$level"
}
try_it
echo "$level"
