package main

// PasswordError diz por que uma senha foi recusada.
type PasswordError struct {
	Reason string
}

func (e *PasswordError) Error() string {
	return "senha recusada: " + e.Reason
}

func validate(password string) *PasswordError {
	if len(password) < 8 {
		return &PasswordError{Reason: "curta demais"}
	}
	return nil
}

// LogIn devolve um erro só quando a senha é recusada.
func LogIn(password string) error {
	var err error = validate(password)
	if err != nil {
		return err
	}
	return nil
}
