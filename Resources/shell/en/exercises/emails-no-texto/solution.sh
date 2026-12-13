#!/bin/bash
# Print the email addresses in the input text, one per line.
grep -oE '[[:alnum:]._-]+@[[:alnum:].-]+\.[[:alpha:]]+'
