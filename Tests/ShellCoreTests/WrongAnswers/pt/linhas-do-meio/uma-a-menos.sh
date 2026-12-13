#!/bin/bash
tail -n +"$1" "$3" | head -n $(( $2 - $1 ))
