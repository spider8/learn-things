#!/bin/bash
sed -n '/^# Database/,/^$/p' "$1"
