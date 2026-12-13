#!/bin/bash
# Print the YYYY-MM-DD dates in the input text, one per line.
grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}'
