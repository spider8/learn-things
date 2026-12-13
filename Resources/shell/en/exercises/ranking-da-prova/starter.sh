#!/bin/bash
# Login and final exam grade (column 4), highest first.
sort -r -k4 grades.txt | cut -d' ' -f1,4
