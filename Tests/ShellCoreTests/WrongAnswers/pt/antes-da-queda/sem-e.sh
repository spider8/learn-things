#!/bin/bash
grep -m1 -F -B "$1" "$2" "$3"
