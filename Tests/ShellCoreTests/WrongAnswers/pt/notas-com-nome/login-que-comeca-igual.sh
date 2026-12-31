#!/bin/bash
sort averages.txt | while read -r login average; do
  line=$(grep "^$login" names.txt) && echo "$login $average ${line#* }"
done
exit 0
