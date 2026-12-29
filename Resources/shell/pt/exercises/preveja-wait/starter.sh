#!/bin/bash
sleep 5 &
kill $!
wait $!
echo "codigo: $?"
