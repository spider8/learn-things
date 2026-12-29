#!/bin/bash
grep -m1 -B "$1" -e "$2" "$3"
