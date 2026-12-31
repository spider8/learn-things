#!/bin/bash
grep "$1" users.txt | cut -d: -f1 | paste -s -d, -
