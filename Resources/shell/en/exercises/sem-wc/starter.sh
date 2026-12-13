#!/bin/bash
# Count the lines of app.log for the user given as argument.
user=$1
n=$(grep "user=$user " app.log | wc -l | tr -d ' ')
echo "$user: $n"
