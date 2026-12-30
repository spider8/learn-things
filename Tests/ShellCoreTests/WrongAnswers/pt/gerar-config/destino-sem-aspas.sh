#!/bin/bash
[ $# -ne 2 ] && { echo "uso: $0 nome porta" >&2; exit 2; }
arquivo=$1.conf
[ -e "$arquivo" ] && { echo "já existe: $arquivo" >&2; exit 1; }
cat > $arquivo <<FIM || exit 1
[$1]
porta = $2
log = /var/log/$1.log
senha = \$SENHA
FIM
echo "criado: $arquivo"
