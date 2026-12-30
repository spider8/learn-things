#!/bin/bash
sort medias.txt | while read -r login media; do
  linha=$(grep "^$login" nomes.txt) && echo "$login $media ${linha#* }"
done
exit 0
