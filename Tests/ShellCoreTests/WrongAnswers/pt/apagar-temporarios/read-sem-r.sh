#!/bin/bash
find "$1" -type f -name '*.tmp' | while read f; do rm "$f"; done
