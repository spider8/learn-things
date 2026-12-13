#!/bin/bash
IFS= read -r answer
case $answer in
  [yY]*)
    echo "confirmed"
    ;;
  [nN]*)
    echo "cancelled"
    exit 1
    ;;
  *)
    echo "please answer y or n" >&2
    exit 2
    ;;
esac
