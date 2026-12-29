## Quatro promessas

Um programa pode guardar seus dados num arquivo JSON e reescrever o arquivo inteiro a cada mudança. Funciona enquanto o arquivo é pequeno, um programa só o usa e nada dá errado no meio de uma gravação. Fora disso, ele falha de três jeitos.

Mudar uma linha custa o arquivo todo. Com um milhão de linhas de 100 bytes, trocar um saldo grava 100 MB de novo. Um banco grava só a página onde a linha está, de 4.096 bytes, 24 mil vezes menos.

Uma queda no meio leva tudo. Para regravar, o `writeFile` do Node primeiro corta o arquivo para zero bytes e depois grava o conteúdo novo. Se a luz acaba entre as duas coisas, sobra um JSON pela metade, que nenhum parser aceita, e a versão velha já não existe.

Dois programas apagam o trabalho um do outro. Os dois leem o saldo 100, um soma 10, o outro soma 20, e cada um grava o arquivo inteiro com a conta que fez. Fica 120, e deviam ser 130. A mudança de quem gravou primeiro sumiu, e nenhum dos dois recebeu um erro.

```figure json-file-breaks
As três falhas de um arquivo reescrito inteiro: o corte no meio, a mudança que some e o custo de mudar uma linha.
```

Um **banco de dados** é o que se usa quando esses casos importam, e ele merece o nome por cumprir quatro promessas:

- **O que foi salvo continua salvo.** Os dados moram num arquivo, e não na memória de um programa rodando, e o arquivo quer dizer a mesma coisa para qualquer programa que o abra.
- **Achar uma linha não exige ler todas.** Numa tabela de linhas de uns 100 bytes, achar um cliente entre dez milhões lê quatro páginas do arquivo; entre mil, duas.
- **Uma mudança acontece inteira ou não acontece.** Uma transferência que debita uma conta e credita outra nunca para no meio, mesmo que a máquina pare.
- **Dois programas podem usar o banco ao mesmo tempo** sem um ver a mudança do outro pela metade.

Os livros juntam essas promessas numa sigla, ACID. A terceira é a **atomicidade**, e a quarta, o **isolamento**. A primeira, quando vale até numa queda de energia, é a **durabilidade**. O C é de **consistência**, as regras que os dados precisam obedecer, e quem as mantém é o programa, apoiado nas outras três. A parte 4 define cada uma.

Este curso constrói as quatro promessas, a partir dos bytes. As partes 1 e 2 cumprem as duas primeiras, a parte 3 ensina o arquivo a responder SQL, e as partes 4 e 5 cumprem as outras duas.

## O arquivo é o contrato

O banco de bolso escreve o mesmo formato de arquivo do SQLite, byte a byte. É uma restrição forte, e o motivo dela é este: pela estimativa do próprio projeto, o SQLite é provavelmente mais usado do que todos os outros bancos somados; o formato do arquivo é documentado, e é o de todas as versões desde a 3.0.0, de 2004; e o `/usr/bin/sqlite3` vem com o macOS. Quando o botão **Conferir com o SQLite** do laboratório roda `PRAGMA integrity_check` no arquivo que as suas peças escreveram, não existe meio acerto nem teste escrito para concordar com você. Ou o SQLite lê todas as páginas e todas as linhas, ou diz o que está malformado.

O formato também responde perguntas que você teria de decidir no escuro: o tamanho de uma página, onde fica o tamanho de uma linha, como um texto se distingue de um número. Cada checkpoint toma uma dessas decisões como dada e pede o código que a cumpre.

## As peças

```figure course-parts
As cinco partes e as peças de cada uma, na ordem em que você as escreve, juntas pelas promessas que cumprem.
```

Uma **varint** escreve um inteiro pequeno em poucos bytes. Um **registro** transforma uma linha em bytes e de volta. Uma **página** guarda registros num bloco de 4.096 bytes, e o **pager** decide quais páginas ficam na memória e quando vão para o disco. Com essas quatro, o arquivo existe. A árvore vem depois: um **cursor** percorre uma tabela em ordem, **inserir** e **remover** mantêm a árvore equilibrada enquanto ela cresce e encolhe, e um **índice** é uma segunda árvore que acha linhas por outra coisa que não o rowid, o número que o SQLite dá a cada linha.

A parte 3 transforma SQL num plano sobre essas árvores. A parte 4 grava toda mudança primeiro num log, para uma queda de energia deixar a mudança inteira ou nada dela, e deixa leitores e um escritor trabalharem ao mesmo tempo. A parte 5 chega mais perto do SQLite de verdade: como ele converte tipos, como muda uma tabela que já tem linhas, e como dois processos dividem um arquivo.

Todo o resto do laboratório, o pequeno console de SQL inclusive, é código pronto que chama as suas peças. Troque o laboratório de **referência** para **minhas peças** e os mesmos comandos passam pelo código que você escreveu.

As peças mexem em bits e bytes o tempo todo. A próxima leitura mostra o que é preciso saber deles antes da primeira peça: hexadecimal, máscaras, a ordem dos bytes de um número e os bytes no JavaScript.
