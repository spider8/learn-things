#!/bin/bash
echo 'ana   8.5    7.0' | awk '{ $2 = 10; print; print NF }'
