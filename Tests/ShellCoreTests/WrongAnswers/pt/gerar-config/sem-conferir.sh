#!/bin/bash
if [ $# -ne 2 ]; then
  echo "uso: $0 nome porta" >&2
  exit 2
fi
file=$1.conf
cat > "$file" <<END
[$1]
port = $2
log = /var/log/$1.log
password = \$PASSWORD
END
echo "criado: $file"
