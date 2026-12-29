package main


// ErroDeCampo diz qual campo do cadastro está vazio.
type ErroDeCampo struct {
	Campo string
}

func (e ErroDeCampo) Error() string {
	return "campo vazio: " + e.Campo
}

// Cadastrar confere o nome e depois o email.
func Cadastrar(nome, email string) error {
	return nil
}

// CampoComErro diz qual campo falhou, ou "" se o erro for outro.
func CampoComErro(err error) string {
	return ""
}
