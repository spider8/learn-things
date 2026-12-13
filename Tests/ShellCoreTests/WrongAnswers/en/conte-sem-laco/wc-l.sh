#!/bin/bash
level=$1
grep " $level " app.log | wc -l
