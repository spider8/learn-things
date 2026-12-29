#!/bin/bash
nivel=fora
mudar() { nivel=mudado; }
testar() {
  local nivel=dentro
  mudar
  echo "$nivel"
}
testar
echo "$nivel"
