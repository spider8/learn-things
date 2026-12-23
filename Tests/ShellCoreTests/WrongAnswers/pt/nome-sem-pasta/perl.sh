#!/bin/bash
for caminho in "$@"; do
  perl -e '$_ = shift; s{.*/}{}; s{\.[^.]*$}{}; print "$_\n"' "$caminho"
done
