#!/bin/bash
ehco oi
echo "$?"
echo 'exit 3' > sair.sh
./sair.sh
echo "$?"
bash sair.sh
echo "$?"
bash -c 'exit 256'
echo "$?"
