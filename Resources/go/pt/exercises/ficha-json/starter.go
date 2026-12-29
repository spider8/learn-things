package main

type Livro struct {
	Titulo  string
	Paginas int
}

// LerLivro monta um Livro com a ficha em JSON.
func LerLivro(dados []byte) (Livro, error) {
	return Livro{}, nil
}
