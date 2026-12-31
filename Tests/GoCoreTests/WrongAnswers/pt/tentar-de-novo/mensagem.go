package main

import (
	"errors"
	"strings"
)

var ErrOutOfStock = errors.New("sem estoque")

// Compara pela mensagem: aceita outro erro com o mesmo texto e quebra com nil.
func CanRetry(err error) bool {
	return strings.HasSuffix(err.Error(), "sem estoque")
}
