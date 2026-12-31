// Faça compilar: Contact pede uma Person, e recebe um Employee.

package main

type Person struct {
	Name  string
	Email string
}

type Employee struct {
	Person
	Department string
}

// Contact devolve o nome e o email, como "Ana <ana@exemplo.com>".
func Contact(p Person) string {
	return p.Name + " <" + p.Email + ">"
}

// Signature devolve o contato do funcionário seguido do setor.
func Signature(e Employee) string {
	return Contact(e) + ", " + e.Department
}
