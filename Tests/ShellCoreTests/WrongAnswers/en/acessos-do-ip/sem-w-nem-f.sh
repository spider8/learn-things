#!/bin/bash
ip=$1
grep -c "$ip" access.log
