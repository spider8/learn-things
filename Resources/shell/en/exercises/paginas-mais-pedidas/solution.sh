#!/bin/bash
# The N most requested pages in access.log, with the count in front.
n=$1
cut -d' ' -f7 access.log | sort | uniq -c | sort -k1,1nr -k2,2 | head -n "$n"
