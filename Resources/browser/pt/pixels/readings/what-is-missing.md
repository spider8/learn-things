## O que o curso construiu

Ainda faltam três peças para escrever: a pintura, o teste de clique e a navegação. Vale ver antes onde elas se encaixam, porque com elas o motor fica completo. As doze peças levam uma página do texto aos pixels e de volta: o tokenizador e o construtor da árvore leem a marcação, o parser de CSS, os seletores e a cascata dão estilo a cada elemento, as caixas, os blocos, as linhas e o layout em linha dão um lugar a tudo, a pintura monta uma lista para desenhar, o teste de clique transforma um clique num elemento, e o leitor de endereços e o histórico levam à próxima página. Os estilos, o layout e os cliques foram conferidos com o WebKit, a marcação com os testes do html5lib e os endereços com os testes de URL da plataforma web.

Um navegador de verdade tem as mesmas etapas, e cada coisa que falta entra em uma delas. Esta leitura percorre o caminho de novo e mostra o que um navegador acrescenta em cada uma.

## Antes do texto: a rede

O primeiro passo do curso recebe o HTML pronto, porque o Navegador de bolso lê as páginas de dentro do app. Um navegador de verdade resolve o nome, abre TCP ou QUIC, negocia o TLS, fala HTTP/1.1, HTTP/2 ou HTTP/3, segue redirecionamentos, guarda um cache e manda cookies. O curso de TCP do Learn Things constrói uma parte disso numa rede de bolso: o próprio TCP, as camadas abaixo dele até um roteador, e um servidor HTTP/1.1 em cima.

O texto também não chega inteiro. O tokenizador trabalha com os primeiros bytes enquanto os outros viajam, e a página aparece aos poucos. O seu guarda o estado entre um caractere e outro, que é o que isso pede.

## Na árvore: o JavaScript

No curso a árvore fica pronta e não muda mais. Um script a lê e a altera a qualquer momento, e com isso o caminho deixa de ser percorrido uma vez só: é daí que vêm as marcas e os quadros de "Quanto custa uma mudança". O **laço de eventos**, definido no padrão do HTML, decide quando os scripts, os temporizadores, as respostas da rede e a pintura têm a vez.

Um motor de JavaScript, como o JavaScriptCore, o V8 ou o SpiderMonkey, é um projeto grande por si só. O primeiro passo dele, do texto à árvore, é o que o curso de Parsers constrói.

## Nas caixas: imagens e fontes

Um `<img>` é um **elemento substituído**: uma caixa cujo conteúdo vem de fora do documento e que tem um tamanho próprio antes de o layout tocar nela. O navegador baixa o arquivo, decodifica o PNG, o JPEG ou o WebP em pixels e, se o HTML não disse a largura e a altura, refaz o layout quando o tamanho chega. É o salto que a página dá debaixo do seu dedo, e os atributos `width` e `height` existem para evitá-lo.

As fontes da web mudam as larguras do mesmo jeito. O `@font-face` aponta para um arquivo, e o texto espera por ele ou troca de fonte quando ele chega, com linhas que quebram em outro lugar.

## No layout: outros jeitos de montar

O fluxo normal é o layout mais antigo da web e ainda o padrão, e as páginas de hoje usam outros também. Os **floats** deixam o texto contornar uma caixa, e o **posicionamento** desloca uma caixa do lugar dela, ou a tira do fluxo, para pô-la em certas coordenadas. O **flexbox** monta os filhos numa linha, dividindo o espaço livre, e o **grid** em linhas e colunas ao mesmo tempo. As **tabelas** têm um layout próprio. Todos recebem uma largura e devolvem uma altura, como `layoutBlock`, e por isso um cabe dentro do outro.

Dentro de uma linha, o curso deixou de fora o `vertical-align`, o `white-space` diferente de `normal`, o texto da direita para a esquerda e a escrita vertical. O texto de verdade também passa por um **moldador**, o HarfBuzz no Chrome e no Firefox e o CoreText no WebKit dos sistemas da Apple, que transforma caracteres em glifos nas escritas em que a forma de uma letra depende das vizinhas.

## Em volta de tudo: processos e segurança

Um navegador roda código de qualquer site, e um erro nesse código não pode derrubar o resto nem ler o que é dos outros. Por isso ele se divide em processos: um para a interface, um para a rede, um para a GPU e vários para o **conteúdo** das páginas. Cada processo de conteúdo roda numa **caixa de areia**: o sistema não o deixa abrir arquivos nem conexões, e ele pede aos outros processos o que precisa.

```figure browser-processes
Cada processo de conteúdo roda numa caixa de areia. Trave um site e veja o que continua de pé em cada navegador.
```

A diferença está nos quadros. No WebKit, por padrão, um `<iframe>` de outro site mora no processo da página que o contém. O Chrome tem o **isolamento de sites**, que dá a ele um processo separado. Ataques como o Spectre usam um defeito do processador para ler qualquer coisa da memória do próprio processo, e com o isolamento os dados da página em volta não estão nela. O preço é memória, porque cada processo repete uma parte do motor.

Dentro do processo, quem separa as páginas é a **política de mesma origem**: um script só lê o que veio do mesmo esquema, host e porta que ele.

## O próximo passo, no mesmo motor

Quatro coisas cabem sobre as suas peças, da menor para a maior. As duas primeiras foram escritas no motor do curso para esta leitura, e deram as mesmas posições que o WebKit em cinco páginas de teste.

1. **`box-sizing: border-box`**, umas 6 linhas. A cascata aceita mais uma propriedade, e `layoutBlock` tira a borda e o preenchimento da largura e da altura pedidas, em vez de somá-los.
2. **`position: relative`**, umas 12 linhas. O layout não muda; depois dele, um percurso soma `left` e `top` à caixa e a tudo o que está dentro. Falta então a pintura, em que essas caixas vão para a linha 6 da ordem completa.
3. **`display: inline-block`**. Um bloco entra em `breakLines` como uma unidade que não se parte. A parte nova é a largura de um bloco que não a declara: é preciso montar o conteúdo dele uma vez para saber quanto ocupa.
4. **Flexbox de uma linha só**. Cada filho diz quanto quer medir, e a sobra se divide na proporção do `flex-grow`. Usa a medida do item anterior, e abre a porta para o resto da especificação.

## Onde ler depois

*Web Browser Engineering*, de Pavel Panchekha e Chris Harrelson, que pode ser lido em [browser.engineering](https://browser.engineering), constrói um navegador em Python e cobre a rede, o JavaScript e o compositor que este curso deixa de fora. O padrão do HTML em [html.spec.whatwg.org](https://html.spec.whatwg.org) é longo, mas legível, e o capítulo de parsing dele é o que o curso seguiu.

O próprio código do WebKit, em `Source/WebCore`, tem as versões reais de cada peça: `html/parser` para o tokenizador e o construtor da árvore, `css` para o parser de CSS, `style` para a cascata, `rendering` e `layout` para as caixas, a pintura e o teste de clique, e `page` para o tratamento de eventos que começa um teste de clique.
