#!/bin/bash
sed -n '/^# Banco de dados/,/^$/p' "$1"
