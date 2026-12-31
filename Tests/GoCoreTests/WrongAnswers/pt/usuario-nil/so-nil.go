package main

type User struct {
	Name string
}

// Esquece o nome vazio.
func Greeting(u *User) string {
	if u == nil {
		return "Olá, visitante!"
	}
	return "Olá, " + u.Name + "!"
}
