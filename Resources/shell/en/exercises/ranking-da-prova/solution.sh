#!/bin/bash
# Login and final exam grade (column 4), highest first.
sort -k4,4nr -k1,1 grades.txt | cut -d' ' -f1,4
