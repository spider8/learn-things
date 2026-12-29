package main


// FieldError says which field of the sign-up is empty.
type FieldError struct {
	Field string
}

func (e FieldError) Error() string {
	return "empty field: " + e.Field
}

// SignUp checks the name and then the email.
func SignUp(name, email string) error {
	return nil
}

// FailedField says which field failed, or "" if the error is a different one.
func FailedField(err error) string {
	return ""
}
