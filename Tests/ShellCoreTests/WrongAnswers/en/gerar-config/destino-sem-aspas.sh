#!/bin/bash
[ $# -ne 2 ] && { echo "usage: $0 name port" >&2; exit 2; }
file=$1.conf
[ -e "$file" ] && { echo "already exists: $file" >&2; exit 1; }
cat > $file <<END || exit 1
[$1]
port = $2
log = /var/log/$1.log
password = \$PASSWORD
END
echo "created: $file"
