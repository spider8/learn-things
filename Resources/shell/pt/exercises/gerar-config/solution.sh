#!/bin/bash
if [ $# -ne 2 ]; then
  echo "uso: $0 nome porta" >&2
  exit 2
fi
arquivo=$1.conf
if [ -e "$arquivo" ]; then
  echo "já existe: $arquivo" >&2
  exit 1
fi
cat > "$arquivo" <<FIM || exit 1
[$1]
porta = $2
log = /var/log/$1.log
senha = \$SENHA
FIM
echo "criado: $arquivo"
