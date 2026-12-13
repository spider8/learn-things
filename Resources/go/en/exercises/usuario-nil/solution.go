package main

// User is someone who has logged in.
type User struct {
	Name string
}

// Greeting greets the user, or the guest when u is nil.
func Greeting(u *User) string {
	if u == nil || u.Name == "" {
		return "Hello, guest!"
	}
	return "Hello, " + u.Name + "!"
}
