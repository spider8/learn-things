#!/bin/bash
IFS= read -r answer
case $answer in
  y | Y | yes | Yes)
    echo "confirmed"
    ;;
  n | N | no | No)
    echo "cancelled"
    ;;
  *)
    echo "please answer y or n" >&2
    exit 2
    ;;
esac
