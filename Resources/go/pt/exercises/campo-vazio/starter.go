package main


// FieldError diz qual campo do cadastro está vazio.
type FieldError struct {
	Field string
}

func (e FieldError) Error() string {
	return "campo vazio: " + e.Field
}

// SignUp confere o nome e depois o email.
func SignUp(name, email string) error {
	return nil
}

// FailedField diz qual campo falhou, ou "" se o erro for outro.
func FailedField(err error) string {
	return ""
}
