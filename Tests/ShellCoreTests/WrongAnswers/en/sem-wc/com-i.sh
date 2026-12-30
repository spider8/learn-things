#!/bin/bash
# Count the lines of app.log for the user given as argument.
user=$1
n=$(grep -i -c "user=$user " app.log)
echo "$user: $n"
