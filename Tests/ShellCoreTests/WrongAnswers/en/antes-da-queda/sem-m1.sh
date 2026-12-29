#!/bin/bash
grep -F -B "$1" -e "$2" "$3"
