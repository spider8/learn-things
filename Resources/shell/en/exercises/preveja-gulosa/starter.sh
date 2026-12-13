#!/bin/bash
line='name="Ann" city="Boston"'
echo "$line" | grep -o '".*"'
