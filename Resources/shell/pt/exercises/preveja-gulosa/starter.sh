#!/bin/bash
linha='nome="Ana" cidade="Recife"'
echo "$linha" | grep -o '".*"'
