#!/bin/bash
# Counts the lines of app.log with the level in the first argument.
level=$1
grep -i -c " $level " app.log
