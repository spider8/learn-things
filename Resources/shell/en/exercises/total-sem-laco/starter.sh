#!/bin/bash
# Add up quantity times price for every sale in the CSV.
total=0
{
  read -r header
  while IFS=, read -r date region product quantity price; do
    total=$(echo "$total + $quantity * $price" | bc)
  done
} < "$1"
printf 'total: %.2f\n' "$total"
