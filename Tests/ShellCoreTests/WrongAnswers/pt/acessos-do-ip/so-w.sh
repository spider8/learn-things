#!/bin/bash
ip=$1
grep -cw "$ip" access.log
