#!/bin/bash
# List the IPs in the file given as argument, without repeats, in text order.
grep -o '([0-9]{1,3}\.){3}[0-9]{1,3}' "$1" | sort -u
