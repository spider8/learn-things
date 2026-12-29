#!/bin/bash
trap 'echo cleaning up' EXIT
trap 'echo got TERM' TERM
kill -s TERM $$
echo "still here"
