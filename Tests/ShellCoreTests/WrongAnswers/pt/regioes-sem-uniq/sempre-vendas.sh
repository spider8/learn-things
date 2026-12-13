#!/bin/bash
tail -n +2 vendas.csv | cut -d, -f2 | sort -u
