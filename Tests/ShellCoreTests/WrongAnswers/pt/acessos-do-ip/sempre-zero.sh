#!/bin/bash
ip=$1
grep -cwF "$ip" access.log
exit 0
