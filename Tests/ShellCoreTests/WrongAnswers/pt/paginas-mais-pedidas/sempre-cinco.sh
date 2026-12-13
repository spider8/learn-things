#!/bin/bash
cut -d' ' -f7 access.log | sort | uniq -c | sort -k1,1nr -k2,2 | head -5
