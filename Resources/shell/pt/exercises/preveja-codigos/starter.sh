#!/bin/bash
ehco oi
echo "$?"
echo 'exit 3' > leave.sh
./leave.sh
echo "$?"
bash leave.sh
echo "$?"
bash -c 'exit 256'
echo "$?"
