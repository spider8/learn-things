#!/bin/bash
level=outside
change() { level=changed; }
try_it() {
  local level=inside
  change
  echo "$level"
}
try_it
echo "$level"
