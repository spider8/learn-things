#!/bin/bash
head -n "$2" "$3" | tail -n $(($2 - $1 + 1))
