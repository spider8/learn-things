#!/bin/bash
find "$1" -type f -name '*.*' | sed 's/.*\///; s/^[^.]*\.//' | tr '[:upper:]' '[:lower:]' | sort | uniq -c | sort -k1,1nr -k2,2
