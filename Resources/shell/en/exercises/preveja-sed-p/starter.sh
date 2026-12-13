#!/bin/bash
printf 'cat\nrat\nbat\n' > animals.txt
sed '/rat/p' animals.txt
