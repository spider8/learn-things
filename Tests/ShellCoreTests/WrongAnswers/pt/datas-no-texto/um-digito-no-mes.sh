#!/bin/bash
# Imprime as datas AAAA-MM-DD do texto da entrada, uma por linha.
grep -oE '[0-9]{4}-[0-9]+-[0-9]{2}'
