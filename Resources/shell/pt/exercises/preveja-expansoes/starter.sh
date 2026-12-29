#!/bin/bash
touch a.txt b.txt
n=3
p='*.txt'
echo {1..$n}
echo $p
echo "$p"
echo $n{a,b}
echo ${n}{a,b}
