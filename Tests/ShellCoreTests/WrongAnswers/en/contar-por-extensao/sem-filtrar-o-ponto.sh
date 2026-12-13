#!/bin/bash
find "$1" -type f | sed 's/.*\.//' | tr '[:upper:]' '[:lower:]' | sort | uniq -c | sort -k1,1nr -k2,2
