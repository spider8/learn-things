package main

import "encoding/json"

type Livro struct {
	Titulo  string `json:"titulo"`
	Paginas int    `json:"num_paginas"`
}

func LerLivro(dados []byte) (Livro, error) {
	var l Livro
	if err := json.Unmarshal(dados, &l); err != nil {
		return Livro{}, err
	}
	return l, nil
}
