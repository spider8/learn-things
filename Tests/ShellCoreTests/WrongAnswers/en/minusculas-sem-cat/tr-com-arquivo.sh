#!/bin/bash
tr -d '[:punct:]' "$1" | tr '[:upper:]' '[:lower:]'
