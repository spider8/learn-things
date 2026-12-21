#!/bin/bash
if [ $# -ne 2 ]; then
  echo "usage: $0 name port" >&2
  exit 2
fi
file=$1.conf
if [ -e "$file" ]; then
  echo "already exists: $file" >&2
  exit 1
fi
cat > "$file" <<END || exit 1
[$1]
port = $2
log = /var/log/$1.log
password = \$PASSWORD
END
echo "created: $file"
