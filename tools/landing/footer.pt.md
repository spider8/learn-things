## Como usar

{{title}} é um dos nove cursos do [Learn Things]({{home}}/blob/main/README.pt-BR.md), um app nativo para macOS. Os cursos dividem a mesma janela e, com ela, o histórico de estudo, a busca em todos os cursos, os marcadores, as anotações e uma revisão diária dos exercícios e perguntas de SQL, Parsers, Rust, Go e Shell. O curso e o código dele moram naquele repositório.

**Baixe** o app na [release mais recente]({{home}}/releases/latest): macOS 26 ou mais novo, em Apple silicon. O app é assinado, mas não é notarizado pela Apple, então na primeira vez o macOS se recusa a abri-lo: abra **Ajustes do Sistema › Privacidade e Segurança** e clique em **Abrir Mesmo Assim**, que pede uma vez a senha de um administrador. As notas da release têm o passo a passo.{{requirement}}

**Ou compile** com Swift 6.2 (Xcode 26 ou as ferramentas de linha de comando equivalentes):

```bash
git clone {{home}}.git
```

```bash
cd learn-things && ./build.sh run -route {{course}}
```

`-route {{course}}` abre o app neste curso. Depois disso ele reabre onde você parou.

## Os outros cursos

{{others}}

{{#standalone}}
## O app independente

Este curso já foi um app separado. A última versão dele está guardada na tag [`standalone-final`](https://github.com/{{owner}}/{{repo}}/tree/standalone-final) deste repositório.

{{/standalone}}
## Licença

MIT. Veja [LICENSE](LICENSE).
