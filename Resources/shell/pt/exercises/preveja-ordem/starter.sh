#!/bin/bash
ls grades.txt missing.txt > out.txt 2>&1
ls grades.txt missing.txt 2>&1 > out.txt
grep -c . out.txt
