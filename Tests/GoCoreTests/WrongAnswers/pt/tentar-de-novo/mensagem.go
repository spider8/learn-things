package main

import (
	"errors"
	"strings"
)

var ErrSemEstoque = errors.New("sem estoque")

// Compara pela mensagem: aceita outro erro com o mesmo texto e quebra com nil.
func PodeTentarDeNovo(err error) bool {
	return strings.HasSuffix(err.Error(), "sem estoque")
}
