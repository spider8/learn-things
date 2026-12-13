#!/bin/bash
ls "$1" | grep '\.' | sed 's/.*\.//' | tr '[:upper:]' '[:lower:]' | sort | uniq -c | sort -k1,1nr -k2,2
