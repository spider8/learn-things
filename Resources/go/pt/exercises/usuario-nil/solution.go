package main

// User é quem fez login.
type User struct {
	Name string
}

// Greeting cumprimenta o usuário, ou o visitante quando u é nil.
func Greeting(u *User) string {
	if u == nil || u.Name == "" {
		return "Olá, visitante!"
	}
	return "Olá, " + u.Name + "!"
}
