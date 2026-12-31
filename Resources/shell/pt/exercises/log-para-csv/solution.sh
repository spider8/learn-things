#!/bin/bash
# As linhas com usuário do log, em CSV: time,user,action,ms
awk 'BEGIN { print "time,user,action,ms" }
$4 ~ /^user=/ {
  sub(/^user=/, "", $4); sub(/^action=/, "", $5); sub(/^took=/, "", $6); sub(/ms$/, "", $6)
  print $2 "," $4 "," $5 "," $6
}' "$1"
