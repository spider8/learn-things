#!/bin/bash
grep -o 'user=[a-z]*' "$1" | sort | uniq -c
