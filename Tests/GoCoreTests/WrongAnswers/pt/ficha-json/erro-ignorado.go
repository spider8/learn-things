package main

import (
	"encoding/json"
	"errors"
)

type Livro struct {
	Titulo  string `json:"titulo"`
	Paginas int    `json:"num_paginas"`
}

func LerLivro(dados []byte) (Livro, error) {
	var l Livro
	json.Unmarshal(dados, &l)
	if l.Titulo == "" {
		return Livro{}, errors.New("livro sem título")
	}
	return l, nil
}
