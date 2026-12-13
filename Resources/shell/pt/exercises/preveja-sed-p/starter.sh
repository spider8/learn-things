#!/bin/bash
printf 'gato\nrato\npato\n' > bichos.txt
sed '/rato/p' bichos.txt
