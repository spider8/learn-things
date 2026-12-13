#!/bin/bash
arquivo=$1
chave=$2
valor=$3
sed -i '' "s|^$chave = .*|$chave = $valor|" "$arquivo"
