#!/bin/bash
# Imprime os e-mails do texto da entrada, um por linha.
grep -oE '[[:alnum:]._-]+@[[:alnum:].-]+\.[[:alpha:]]+'
