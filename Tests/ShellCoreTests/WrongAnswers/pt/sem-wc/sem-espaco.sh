#!/bin/bash
user=$1
n=$(grep -c "user=$user" app.log)
echo "$user: $n"
