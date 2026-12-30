#!/bin/bash
grep -oE '[[:alnum:]._-]+@[[:alnum:].-]+\.[[:alpha:]]+' | sort -u
