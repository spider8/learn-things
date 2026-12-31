#!/bin/bash
for path in "$@"; do
  perl -e '$_ = shift; s{.*/}{}; s{\.[^.]*$}{}; print "$_\n"' "$path"
done
