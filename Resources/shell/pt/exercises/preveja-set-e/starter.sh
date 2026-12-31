#!/bin/bash
set -e
check() {
  false
  echo "a"
}
check && echo "b"
check
echo "c"
