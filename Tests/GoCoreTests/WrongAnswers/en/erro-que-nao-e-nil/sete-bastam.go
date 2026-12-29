package main

// PasswordError says why a password was rejected.
type PasswordError struct {
	Reason string
}

func (e *PasswordError) Error() string {
	return "password rejected: " + e.Reason
}

func validate(password string) error {
	if len(password) < 7 {
		return &PasswordError{Reason: "too short"}
	}
	return nil
}

// LogIn returns an error only when the password is rejected.
func LogIn(password string) error {
	return validate(password)
}
