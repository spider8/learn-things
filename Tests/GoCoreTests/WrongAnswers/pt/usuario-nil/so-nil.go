package main

type Usuario struct {
	Nome string
}

// Esquece o nome vazio.
func Saudacao(u *Usuario) string {
	if u == nil {
		return "Olá, visitante!"
	}
	return "Olá, " + u.Nome + "!"
}
