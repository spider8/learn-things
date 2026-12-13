#!/bin/bash
tail -n +2 sales.csv | cut -d, -f2 | sort -u
