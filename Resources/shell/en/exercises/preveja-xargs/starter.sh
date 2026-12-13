#!/bin/bash
printf 'one two\nthree four five\n' | xargs -n 2 echo
