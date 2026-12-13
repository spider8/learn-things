#!/bin/bash
# List the IPs in the file given as argument, without repeats, in order.
grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' "$1" | sort -u
