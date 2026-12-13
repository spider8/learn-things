#!/bin/bash
usuario=$1
n=$(grep -c "user=$usuario" app.log)
echo "$usuario: $n"
