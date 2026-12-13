#!/bin/bash
# Print lines $1 to $2 of file $3.
start=$1
end=$2
file=$3
tail -n +"$start" "$file" | head -n $((end - start + 1))
