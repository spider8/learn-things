#!/bin/bash
grep -m1 -F -C "$1" -e "$2" "$3"
