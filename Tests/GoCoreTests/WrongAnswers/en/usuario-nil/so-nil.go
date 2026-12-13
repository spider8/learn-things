package main

type User struct {
	Name string
}

// Forgets the empty name.
func Greeting(u *User) string {
	if u == nil {
		return "Hello, guest!"
	}
	return "Hello, " + u.Name + "!"
}
