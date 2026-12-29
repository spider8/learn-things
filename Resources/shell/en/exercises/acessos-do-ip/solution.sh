#!/bin/bash
# Print how many lines of access.log come from the IP given as argument.
ip=$1
cut -d' ' -f1 access.log | grep -cxF "$ip"
