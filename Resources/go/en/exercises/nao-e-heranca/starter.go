// Make it compile: Contact asks for a Person, and gets an Employee.

package main

type Person struct {
	Name  string
	Email string
}

type Employee struct {
	Person
	Department string
}

// Contact returns the name and the email, like "Ana <ana@example.com>".
func Contact(p Person) string {
	return p.Name + " <" + p.Email + ">"
}

// Signature returns the employee's contact followed by the department.
func Signature(e Employee) string {
	return Contact(e) + ", " + e.Department
}
