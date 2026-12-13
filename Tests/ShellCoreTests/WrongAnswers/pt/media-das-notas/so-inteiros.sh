#!/bin/bash
read -r nome n1 n2 n3
echo "$nome: $(( (n1 + n2 + n3) / 3 ))"
