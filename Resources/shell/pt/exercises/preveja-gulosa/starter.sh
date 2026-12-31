#!/bin/bash
line='name="Ana" city="Recife"'
echo "$line" | grep -o '".*"'
