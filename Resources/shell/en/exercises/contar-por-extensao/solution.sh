#!/bin/bash
# How many files of each extension are in the given folder and its subfolders.
find "$1" -type f -name '*.*' | sed 's/.*\.//' | tr '[:upper:]' '[:lower:]' | sort | uniq -c | sort -k1,1nr -k2,2
