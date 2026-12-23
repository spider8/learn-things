#!/bin/bash
# Lista os IPs do arquivo do argumento, sem repetir, em ordem de texto.
grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' "$1" | sort -u
