#!/bin/bash
grep -c 'checkout' app.log
grep -c 'DEBUG' app.log
echo "código: $?"
