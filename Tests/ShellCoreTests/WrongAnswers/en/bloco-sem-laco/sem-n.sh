#!/bin/bash
sed '/^# Database$/,/^$/p' "$1"
