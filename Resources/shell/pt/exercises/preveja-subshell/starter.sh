#!/bin/bash
x=1
cd /tmp
( x=2; cd /; echo "dentro: $x $PWD" )
echo "fora: $x $PWD"
{ x=3; cd /; }
echo "depois das chaves: $x $PWD"
