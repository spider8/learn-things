#!/bin/bash
[ $# -ne 2 ] && { echo "uso: $0 nome porta" >&2; exit 2; }
file=$1.conf
[ -e "$file" ] && { echo "já existe: $file" >&2; exit 1; }
cat > $file <<END || exit 1
[$1]
port = $2
log = /var/log/$1.log
password = \$PASSWORD
END
echo "criado: $file"
