#!/bin/bash
printf 'gato\nrato\npato\n' > animals.txt
sed '/rato/p' animals.txt
