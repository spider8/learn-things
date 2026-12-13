package main

// Usuario é quem fez login.
type Usuario struct {
	Nome string
}

// Saudacao cumprimenta o usuário, ou o visitante quando u é nil.
func Saudacao(u *Usuario) string {
	return "Olá, " + u.Nome + "!"
}
