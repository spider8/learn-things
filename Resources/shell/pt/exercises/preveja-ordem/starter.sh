#!/bin/bash
ls notas.txt nada.txt > saida.txt 2>&1
ls notas.txt nada.txt 2>&1 > saida.txt
grep -c . saida.txt
