#!/bin/bash
x=1
cd /tmp
( x=2; cd /; echo "inside: $x $PWD" )
echo "outside: $x $PWD"
{ x=3; cd /; }
echo "after the braces: $x $PWD"
