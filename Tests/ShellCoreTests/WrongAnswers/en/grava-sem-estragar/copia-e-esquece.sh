#!/bin/bash
cp "$1" "$1.bak" && sort "$1.bak" > "$1"
