#!/bin/bash
sed '/^# Banco de dados$/,/^$/p' "$1"
