#!/bin/bash
# Print the file with each YYYY-MM-DD date replaced by MM/DD/YYYY.
sed -E 's|([0-9]{4})-([0-9]{2})-([0-9]{2})|\2/\3/\1|g' "$1"
