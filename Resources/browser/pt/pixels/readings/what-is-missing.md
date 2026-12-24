## O que o curso construiu

Doze peças levam uma página do texto aos pixels e de volta: o tokenizador e o construtor da árvore leem a marcação, o parser de CSS, os seletores e a cascata dão estilo a cada elemento, as caixas, os blocos, as linhas e o layout em linha dão um lugar a tudo, a pintura monta uma lista para desenhar, o teste de clique transforma um clique num elemento, e o leitor de endereços e o histórico levam à próxima página. Os estilos, o layout e os cliques foram conferidos com o WebKit, a marcação com os testes do html5lib e os endereços com os testes de URL da plataforma web. O que vem a seguir é o que um navegador de verdade tem além disso, e onde ler sobre cada parte.

## Mais jeitos de montar uma página

O fluxo normal é o layout mais antigo da web e ainda o padrão, e as páginas de hoje usam outros também. Os **floats** deixam o texto contornar uma caixa, e o **posicionamento** desloca uma caixa do lugar dela, ou a tira do fluxo, para pô-la em certas coordenadas. O **flexbox** monta os filhos numa linha, dividindo o espaço livre, e o **grid** em linhas e colunas ao mesmo tempo. As **tabelas** têm um layout próprio. Cada um tem a própria especificação, e o flexbox é um caminho natural para construir depois deste curso, sobre as mesmas caixas.

Dentro de uma linha, o curso deixou de fora o `vertical-align`, o `white-space` diferente de `normal`, o texto da direita para a esquerda e a escrita vertical. O texto de verdade também passa por um **moldador**, o HarfBuzz no Chrome e no Firefox e o CoreText no WebKit dos sistemas da Apple, que transforma caracteres em glifos nas escritas em que a forma de uma letra depende das vizinhas.

## Imagens e fontes

Um `<img>` é um **elemento substituído**: o conteúdo dele vem de fora do documento, e ele tem um tamanho próprio antes de o layout tocar nele. O navegador baixa o arquivo, decodifica o PNG, o JPEG ou o WebP em pixels, e refaz o layout da página quando o tamanho chega. As fontes da web funcionam do mesmo jeito: o `@font-face` aponta para um arquivo, e o texto espera por ele ou troca de fonte quando ele chega.

## A rede

O Navegador de bolso lê as páginas de dentro do app, e por isso o curso nunca abre uma conexão. Um navegador de verdade resolve o nome, abre TCP ou QUIC, negocia o TLS, fala HTTP/1.1, HTTP/2 ou HTTP/3, segue redirecionamentos, guarda um cache e manda cookies. O curso de TCP do Learn Things constrói uma parte disso numa rede de bolso: o próprio TCP, as camadas abaixo dele até um roteador, e um servidor HTTP/1.1 em cima.

## JavaScript

Um script pode ler e mudar o DOM a qualquer momento, e isso muda o jeito como tudo no curso roda. O motor marca o que ficou desatualizado e refaz a cascata e o layout só do que mudou, em vez de começar do zero. Um motor de JavaScript, como o JavaScriptCore, o V8 ou o SpiderMonkey, é um projeto grande por si só; o primeiro passo dele, do texto à árvore, é o que o curso de Parsers constrói. O **laço de eventos**, definido no padrão do HTML, decide quando os scripts, os temporizadores, as respostas da rede e a pintura têm a vez.

## Processos e segurança

Um navegador roda código de qualquer site, e por isso mantém os sites separados. O WebKit se divide em processos: para o conteúdo das páginas, para a rede e para a GPU. O Chrome tem o **isolamento de sites**, que põe páginas de sites diferentes em processos diferentes. Cada processo de conteúdo roda numa caixa de areia, e a **política de mesma origem** impede uma página de ler o que outro site mandou.

## Onde ler depois

*Web Browser Engineering*, de Pavel Panchekha e Chris Harrelson, que pode ser lido em [browser.engineering](https://browser.engineering), constrói um navegador em Python e cobre a rede, o JavaScript e o compositor que este curso deixa de fora. O padrão do HTML em [html.spec.whatwg.org](https://html.spec.whatwg.org) é longo, mas legível, e o capítulo de parsing dele é o que o curso seguiu. O próprio código do WebKit, em `Source/WebCore`, tem as versões reais de cada peça: `html/parser` para o tokenizador e o construtor da árvore, `css` para o parser de CSS, `style` para a cascata, `rendering` e `layout` para as caixas, a pintura e o teste de clique, e `page` para o tratamento de eventos que começa um teste de clique.
