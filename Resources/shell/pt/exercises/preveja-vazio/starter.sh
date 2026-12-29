#!/bin/bash
echo xaax | sed 's/a*/-/'
echo xaax | sed 's/a*/-/g'
echo xaax | sed -E 's/a+/-/'
