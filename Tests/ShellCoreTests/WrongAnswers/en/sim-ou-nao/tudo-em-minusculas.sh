#!/bin/bash
IFS= read -r answer
case $(echo "$answer" | tr '[:upper:]' '[:lower:]') in
  y | yes) echo "confirmed" ;;
  n | no) echo "cancelled"; exit 1 ;;
  *) echo "please answer y or n" >&2; exit 2 ;;
esac
