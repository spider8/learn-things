package main

// Usuario é quem fez login.
type Usuario struct {
	Nome string
}

// Saudacao cumprimenta o usuário, ou o visitante quando u é nil.
func Saudacao(u *Usuario) string {
	if u == nil || u.Nome == "" {
		return "Olá, visitante!"
	}
	return "Olá, " + u.Nome + "!"
}
