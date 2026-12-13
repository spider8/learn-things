#!/bin/bash
# Print the database block: from the "# Database" line to the first
# blank line after it.
sed -n '/^# Database$/,/^$/p' "$1"
