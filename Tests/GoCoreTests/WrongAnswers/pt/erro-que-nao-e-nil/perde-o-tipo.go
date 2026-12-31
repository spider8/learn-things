package main

import "errors"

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
	if e := validate(password); e != nil {
		return errors.New(e.Error())
	}
	return nil
}
