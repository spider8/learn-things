#!/bin/bash
nivel=$1
grep " $nivel " app.log | wc -l
