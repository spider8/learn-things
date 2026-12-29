#!/bin/bash
trap 'echo limpando' EXIT
trap 'echo recebi TERM' TERM
kill -s TERM $$
echo "ainda aqui"
