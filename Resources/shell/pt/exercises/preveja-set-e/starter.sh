#!/bin/bash
set -e
conferir() {
  false
  echo "a"
}
conferir && echo "b"
conferir
echo "c"
