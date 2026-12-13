#!/bin/bash
# As N páginas mais pedidas em access.log, com a contagem na frente.
n=$1
cut -d' ' -f7 access.log | sort | uniq -c | sort -k1,1nr -k2,2 | head -n "$n"
