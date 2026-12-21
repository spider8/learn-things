// Os tipos do JavaScript que o editor sugere, lidos pelo leitor de declarações do próprio app.
// Mesmos membros, ordem e assinaturas de builtins.en.d.ts; só a documentação muda.

/** Texto. Uma string nunca muda: todo método devolve um valor novo. */
interface String {
    /** Quantas unidades UTF-16 o texto tem. Um emoji costuma contar como 2 ou mais. */
    readonly length: number;
    /** Devolve o caractere em `index`; um índice negativo conta a partir do fim, então `at(-1)` é o último. Fora do texto, devolve `undefined`. */
    at(index: number): string | undefined;
    /** Devolve o caractere em `index`, ou uma string vazia quando o índice está fora do texto. */
    charAt(index: number): string;
    /** Devolve o código (0 a 65535) da unidade UTF-16 em `index`. Depois do fim, devolve `NaN`. */
    charCodeAt(index: number): number;
    /** Devolve o code point inteiro que começa em `index`, mesmo quando ele ocupa duas unidades, como um emoji. Depois do fim, devolve `undefined`. */
    codePointAt(index: number): number | undefined;
    /** Devolve este texto seguido dos outros. O operador `+` faz o mesmo. */
    concat(...strings: string[]): string;
    /** Diz se o texto termina com `search`. Com `end`, olha só os primeiros `end` caracteres. */
    endsWith(search: string, end?: number): boolean;
    /** Diz se `search` aparece no texto, procurando a partir de `start`. Não aceita RegExp. */
    includes(search: string, start?: number): boolean;
    /** Devolve o índice da primeira ocorrência de `search` a partir de `start`. Quando não há, devolve -1, que conta como verdadeiro num `if`. */
    indexOf(search: string, start?: number): number;
    /** Devolve o índice da última ocorrência de `search`, ou -1 quando não há. */
    lastIndexOf(search: string, start?: number): number;
    /** Compara em ordem alfabética: negativo quando este texto vem antes, positivo quando vem depois, 0 quando se equivalem. Serve dentro do `sort`. */
    localeCompare(other: string): number;
    /** Devolve a primeira correspondência com os grupos, ou `null`. Com a flag `g`, devolve só os textos encontrados, sem grupos nem índice. */
    match(regexp: string | RegExp): RegExpExecArray | null;
    /** Percorre todas as correspondências, cada uma com os grupos e o índice. A RegExp precisa da flag `g`; sem ela, lança TypeError. */
    matchAll(regexp: RegExp): IterableIterator<RegExpExecArray>;
    /** Devolve o texto numa só forma Unicode (`NFC`, se você não disser outra). Assim, uma letra acentuada escrita de dois jeitos fica igual na comparação. */
    normalize(form?: string): string;
    /** Devolve o texto completado no fim, com espaços ou com `fill`, até `length`. Um texto que já tem esse tamanho volta como está. */
    padEnd(length: number, fill?: string): string;
    /** Devolve o texto completado no começo, com espaços ou com `fill`, até `length`. `"7".padStart(2, "0")` dá `"07"`. */
    padStart(length: number, fill?: string): string;
    /** Devolve o texto repetido `count` vezes. Um número negativo lança RangeError. */
    repeat(count: number): string;
    /** Devolve uma cópia com a correspondência trocada por um texto ou pelo resultado de uma função. Sem a flag `g`, só a primeira muda. */
    replace(search: string | RegExp, replacement: string | ((match: string, ...groups: any[]) => string)): string;
    /** Devolve uma cópia com todas as ocorrências trocadas. Quando `search` é uma RegExp, ela precisa da flag `g`. */
    replaceAll(search: string | RegExp, replacement: string | ((match: string, ...groups: any[]) => string)): string;
    /** Devolve o índice da primeira correspondência, ou -1 quando não há. */
    search(regexp: RegExp): number;
    /** Devolve o trecho de `start` até `end`, sem incluir `end`. Números negativos contam a partir do fim. */
    slice(start?: number, end?: number): string;
    /** Devolve um array com as partes entre os separadores. Dividir por `""` separa unidades UTF-16 e corta um emoji ao meio; `[...texto]` não corta. */
    split(separator: string | RegExp, limit?: number): string[];
    /** Diz se o texto tem `search` exatamente em `start` (0, se você não disser outro). */
    startsWith(search: string, start?: number): boolean;
    /** Devolve o trecho de `start` até `end`, sem incluir `end`. Ao contrário de `slice`, um número negativo vale 0, e `start` maior que `end` troca os dois de lugar. */
    substring(start: number, end?: number): string;
    /** Devolve o texto em minúsculas. */
    toLowerCase(): string;
    /** Devolve o texto em maiúsculas. O tamanho pode mudar: `"ß"` vira `"SS"`. */
    toUpperCase(): string;
    /** Devolve o texto sem os espaços das duas pontas, quebras de linha incluídas. */
    trim(): string;
    /** Devolve o texto sem os espaços do fim. */
    trimEnd(): string;
    /** Devolve o texto sem os espaços do começo. */
    trimStart(): string;
}

/** Um número, inteiro ou com casas decimais, sempre em ponto flutuante de 64 bits. */
interface Number {
    /** Devolve um texto com exatamente `digits` casas decimais (0, se você não disser), arredondado. O resultado é uma string, não um número. */
    toFixed(digits?: number): string;
    /** Devolve um texto com `digits` algarismos significativos. Pode usar expoente, como `"1.2e+5"`. */
    toPrecision(digits?: number): string;
    /** Devolve um texto com expoente e `digits` casas depois do ponto: `(1500).toExponential(1)` dá `"1.5e+3"`. */
    toExponential(digits?: number): string;
    /** Devolve o número como texto, em base 10 ou na base `radix` (2 a 36). `(255).toString(16)` dá `"ff"`. */
    toString(radix?: number): string;
    /** Devolve o número como se escreve num idioma, com separadores: `(1234.5).toLocaleString("pt-BR")` dá `"1.234,5"`. */
    toLocaleString(locale?: string): string;
}

/** `true` ou `false`. */
interface Boolean {
    /** Devolve `"true"` ou `"false"`, como texto. Os dois contam como verdadeiro num `if`. */
    toString(): string;
    /** Devolve o próprio valor, `true` ou `false`. */
    valueOf(): boolean;
}

/** Uma expressão regular: um padrão de texto para procurar. */
interface RegExp {
    /** O padrão como texto, sem as barras e as flags. */
    readonly source: string;
    /** As flags como texto, em ordem alfabética, como `"gi"`. */
    readonly flags: string;
    /** Diz se tem a flag `g`, que procura todas as correspondências. */
    readonly global: boolean;
    /** Diz se tem a flag `i`, que trata maiúsculas e minúsculas como iguais. */
    readonly ignoreCase: boolean;
    /** Diz se tem a flag `m`, com a qual `^` e `$` também casam no começo e no fim de cada linha. */
    readonly multiline: boolean;
    /** Diz se tem a flag `s`, com a qual `.` também casa com uma quebra de linha. */
    readonly dotAll: boolean;
    /** Diz se tem a flag `y`, que só casa exatamente em `lastIndex`. */
    readonly sticky: boolean;
    /** Diz se tem a flag `u`, que lê code points inteiros em vez de unidades UTF-16. */
    readonly unicode: boolean;
    /** Onde começa o próximo `exec` ou `test`, só com a flag `g` ou `y`. Você pode mudar o valor. */
    lastIndex: number;
    /** Devolve a correspondência com os grupos e o índice, ou `null`. Com a flag `g` ou `y`, guarda `lastIndex`, e a próxima chamada continua dali. */
    exec(text: string): RegExpExecArray | null;
    /** Diz se o padrão casa com o texto. Com a flag `g` ou `y`, mexe em `lastIndex`, e repetir a chamada pode dar outra resposta. */
    test(text: string): boolean;
    /** Devolve a expressão como se escreve no código, com barras e flags: `"/[0-9]+/g"`. */
    toString(): string;
}

/** O que `exec` e `match` devolvem: a posição 0 tem a correspondência inteira, e as seguintes têm os grupos. */
interface RegExpExecArray extends Array<string> {
    /** Onde a correspondência começa no texto. */
    index: number;
    /** O texto inteiro em que a busca foi feita. */
    input: string;
    /** Os grupos com nome, como `(?<ano>[0-9]+)`, pelo nome. É `undefined` quando o padrão não tem nenhum. */
    groups: Record<string, string> | undefined;
}

/** Uma lista de valores em ordem, com índices a partir de 0. */
interface Array<T> {
    /** Quantos itens o array tem. Atribuir um número menor corta os itens do fim. */
    length: number;
    /** Devolve o item em `index`; um índice negativo conta a partir do fim, então `at(-1)` é o último. Fora do array, devolve `undefined`. */
    at(index: number): T | undefined;
    /** Acrescenta itens no fim. Muda o array e devolve o novo tamanho, não o array. */
    push(...items: T[]): number;
    /** Tira o último item e o devolve. Muda o array; quando está vazio, devolve `undefined`. */
    pop(): T | undefined;
    /** Tira o primeiro item e o devolve. Muda o array, e os outros itens voltam uma posição. */
    shift(): T | undefined;
    /** Acrescenta itens no começo. Muda o array e devolve o novo tamanho. */
    unshift(...items: T[]): number;
    /** Devolve uma cópia do trecho de `start` até `end`, sem incluir `end`. Não muda o array; quem muda é `splice`. */
    slice(start?: number, end?: number): T[];
    /** Tira `deleteCount` itens a partir de `start` e põe os novos no lugar. Muda o array e devolve os itens tirados; sem `deleteCount`, tira até o fim. */
    splice(start: number, deleteCount?: number, ...items: T[]): T[];
    /** Devolve um array novo com os itens deste seguidos dos outros. Não muda nenhum deles. */
    concat(...items: (T | T[])[]): T[];
    /** Devolve um texto com todos os itens, com `separator` entre eles. Sem ele, o separador é uma vírgula. */
    join(separator?: string): string;
    /** Devolve um array novo com o resultado da função para cada item. Não muda o original. */
    map<U>(callback: (value: T, index: number) => U): U[];
    /** Devolve um array novo só com os itens para os quais a função devolve verdadeiro. Não muda o original. */
    filter(predicate: (value: T, index: number) => boolean): T[];
    /** Faz um `map` e junta num array só os arrays que a função devolve, um nível abaixo. */
    flatMap<U>(callback: (value: T, index: number) => U | U[]): U[];
    /** Devolve um array novo com os arrays de dentro abertos, um nível ou quantos `depth` disser. */
    flat(depth?: number): any[];
    /** Percorre os itens da esquerda para a direita acumulando um valor, e o devolve. Sem `initial`, um array vazio lança TypeError. */
    reduce<U>(callback: (total: U, value: T, index: number) => U, initial?: U): U;
    /** Faz o mesmo que `reduce`, do último item para o primeiro. */
    reduceRight<U>(callback: (total: U, value: T, index: number) => U, initial?: U): U;
    /** Chama a função para cada item e não devolve nada. Um `return` dentro dela só passa ao próximo item; para parar antes, use `for...of`. */
    forEach(callback: (value: T, index: number) => void): void;
    /** Devolve o primeiro item para o qual a função devolve verdadeiro, ou `undefined` quando não há. */
    find(predicate: (value: T, index: number) => boolean): T | undefined;
    /** Devolve o índice do primeiro item para o qual a função devolve verdadeiro, ou -1 quando não há. */
    findIndex(predicate: (value: T, index: number) => boolean): number;
    /** Devolve o último item para o qual a função devolve verdadeiro, ou `undefined` quando não há. */
    findLast(predicate: (value: T, index: number) => boolean): T | undefined;
    /** Devolve o índice do último item para o qual a função devolve verdadeiro, ou -1 quando não há. */
    findLastIndex(predicate: (value: T, index: number) => boolean): number;
    /** Devolve o índice do primeiro item igual (`===`) a `item`, ou -1 quando não há. Dois objetos com o mesmo conteúdo não são iguais. */
    indexOf(item: T, start?: number): number;
    /** Devolve o índice do último item igual (`===`) a `item`, ou -1 quando não há. */
    lastIndexOf(item: T, start?: number): number;
    /** Diz se o array tem `item`. Encontra `NaN`, o que `indexOf` não faz. */
    includes(item: T, start?: number): boolean;
    /** Diz se a função devolve verdadeiro para pelo menos um item. Num array vazio, a resposta é `false`. */
    some(predicate: (value: T, index: number) => boolean): boolean;
    /** Diz se a função devolve verdadeiro para todos os itens. Num array vazio, a resposta é `true`. */
    every(predicate: (value: T, index: number) => boolean): boolean;
    /** Ordena o próprio array e o devolve. Sem `compare`, compara como texto, e 10 vem antes de 9; para números, use `(a, b) => a - b`. */
    sort(compare?: (a: T, b: T) => number): T[];
    /** Devolve uma cópia ordenada, sem mudar o array. Sem `compare`, compara como texto, igual a `sort`. */
    toSorted(compare?: (a: T, b: T) => number): T[];
    /** Inverte a ordem do próprio array e o devolve. Para uma cópia, use `toReversed`. */
    reverse(): T[];
    /** Devolve uma cópia na ordem inversa, sem mudar o array. */
    toReversed(): T[];
    /** Faz o que `splice` faz, mas numa cópia. Devolve a cópia inteira, não os itens tirados. */
    toSpliced(start: number, deleteCount?: number, ...items: T[]): T[];
    /** Devolve uma cópia com o item em `index` trocado. Um índice fora do array lança RangeError. */
    with(index: number, value: T): T[];
    /** Põe `value` em todas as posições, ou de `start` até `end`. Muda o array; um objeto é o mesmo em todas as posições, não uma cópia. */
    fill(value: T, start?: number, end?: number): T[];
    /** Percorre os pares de índice e item: `for (const [i, x] of lista.entries())`. */
    entries(): IterableIterator<[number, T]>;
    /** Percorre os índices, de 0 ao último. */
    keys(): IterableIterator<number>;
    /** Percorre os itens em ordem, como o `for...of`. */
    values(): IterableIterator<T>;
}

/** Pares de chave e valor, na ordem em que entraram. A chave pode ser de qualquer tipo. */
interface Map<K, V> {
    /** Quantos pares ele tem. É uma propriedade, sem parênteses, e não existe `length`. */
    readonly size: number;
    /** Devolve o valor da chave, ou `undefined` quando ela não existe. Um objeto usado como chave só é encontrado com aquele mesmo objeto. */
    get(key: K): V | undefined;
    /** Guarda o valor na chave, no lugar do anterior. Muda o mapa e devolve o próprio mapa. */
    set(key: K, value: V): Map<K, V>;
    /** Diz se a chave existe, mesmo quando o valor dela é `undefined`. */
    has(key: K): boolean;
    /** Tira a chave e o valor dela. Muda o mapa e diz se a chave existia. */
    delete(key: K): boolean;
    /** Tira todos os pares. */
    clear(): void;
    /** Chama a função para cada par. O valor vem primeiro, e a chave depois. */
    forEach(callback: (value: V, key: K) => void): void;
    /** Percorre as chaves, na ordem em que entraram. Não é um array; `[...mapa.keys()]` cria um. */
    keys(): IterableIterator<K>;
    /** Percorre os valores, na ordem em que entraram. Não é um array; `[...mapa.values()]` cria um. */
    values(): IterableIterator<V>;
    /** Percorre os pares `[chave, valor]`, na ordem em que entraram, como o `for...of` no mapa. */
    entries(): IterableIterator<[K, V]>;
}

/** Valores sem repetição, na ordem em que entraram. */
interface Set<T> {
    /** Quantos valores ele tem. É uma propriedade, sem parênteses, e não existe `length`. */
    readonly size: number;
    /** Acrescenta o valor, se ele ainda não está lá. Muda o conjunto e devolve o próprio conjunto, então não diz se o valor era novo. */
    add(value: T): Set<T>;
    /** Diz se o valor está no conjunto. Dois objetos com o mesmo conteúdo são valores diferentes. */
    has(value: T): boolean;
    /** Tira o valor. Muda o conjunto e diz se o valor estava lá. */
    delete(value: T): boolean;
    /** Tira todos os valores. */
    clear(): void;
    /** Chama a função para cada valor, na ordem em que entraram. */
    forEach(callback: (value: T) => void): void;
    /** Percorre os valores, na ordem em que entraram. Não é um array; `[...conjunto]` cria um. */
    values(): IterableIterator<T>;
    /** Devolve um conjunto novo com os valores dos dois. Não muda nenhum deles. */
    union(other: Set<T>): Set<T>;
    /** Devolve um conjunto novo só com os valores que estão nos dois. */
    intersection(other: Set<T>): Set<T>;
    /** Devolve um conjunto novo com os valores deste que não estão no outro. */
    difference(other: Set<T>): Set<T>;
    /** Diz se todos os valores deste conjunto também estão no outro. */
    isSubsetOf(other: Set<T>): boolean;
}

/** Uma sequência que entrega um valor por vez e só pode ser percorrida uma vez. `[...it]` a transforma num array. */
interface IterableIterator<T> {
    /** Avança um passo e devolve `{ value, done }`. Depois do último valor, `done` é `true`. */
    next(): IteratorResult<T>;
    /** Devolve um array com os valores que faltam, e esgota a sequência. */
    toArray(): T[];
}

/** O que o `next()` de um iterador devolve. */
interface IteratorResult<T> {
    /** O valor deste passo. Quando `done` é `true`, costuma ser `undefined`. */
    value: T;
    /** Diz se a sequência acabou. */
    done: boolean;
}

/** Um bloco de bytes crus. Para ler ou escrever nele, use um `Uint8Array` ou uma `DataView` por cima. */
interface ArrayBuffer {
    /** Quantos bytes o bloco tem. */
    readonly byteLength: number;
    /** Devolve um bloco novo com uma cópia dos bytes de `start` até `end`, sem incluir `end`. */
    slice(start: number, end?: number): ArrayBuffer;
}

/** Uma lista de bytes, de tamanho fixo. Cada item vai de 0 a 255, e um número maior guarda só os 8 bits mais baixos: 256 vira 0. */
interface Uint8Array {
    /** Quantos bytes ele tem. O tamanho não muda depois de criado, e não existe `push`. */
    readonly length: number;
    /** O bloco de memória por baixo dos bytes. Pode ser maior que este array, quando ele veio de `subarray`. */
    readonly buffer: ArrayBuffer;
    /** O tamanho em bytes, aqui igual a `length`. */
    readonly byteLength: number;
    /** Onde este array começa dentro de `buffer`. Passe esse valor ao criar uma `DataView` sobre os mesmos bytes. */
    readonly byteOffset: number;
    /** Devolve o byte em `index`; um índice negativo conta a partir do fim. Fora do array, devolve `undefined`. */
    at(index: number): number | undefined;
    /** Copia todos os bytes de `source` para este array, a partir de `offset`. Quando não cabem, lança RangeError. */
    set(source: Uint8Array | number[], offset?: number): void;
    /** Devolve uma cópia dos bytes de `start` até `end`, sem incluir `end`. Mudar a cópia não mexe no original. */
    slice(start?: number, end?: number): Uint8Array;
    /** Devolve uma vista dos mesmos bytes, sem copiar. Escrever nela muda o original; para uma cópia, use `slice`. */
    subarray(start?: number, end?: number): Uint8Array;
    /** Escreve `value` em todos os bytes, ou de `start` até `end`. Muda o array e devolve o próprio array. */
    fill(value: number, start?: number, end?: number): Uint8Array;
    /** Copia os bytes de `start` até `end` para a posição `target` do mesmo array, mesmo quando os dois trechos se sobrepõem. O tamanho continua o mesmo. */
    copyWithin(target: number, start: number, end?: number): Uint8Array;
    /** Devolve o índice do primeiro byte igual a `byte` a partir de `start`, ou -1 quando não há. */
    indexOf(byte: number, start?: number): number;
    /** Diz se o array tem aquele byte. */
    includes(byte: number, start?: number): boolean;
    /** Devolve um texto com os bytes em decimal, com `separator` entre eles (uma vírgula, se você não disser outro). */
    join(separator?: string): string;
    /** Devolve um `Uint8Array` novo com o resultado para cada byte. Os resultados também viram bytes; para textos ou números maiores, use `Array.from`. */
    map(callback: (value: number, index: number) => number): Uint8Array;
    /** Devolve um `Uint8Array` novo só com os bytes para os quais a função devolve verdadeiro. */
    filter(predicate: (value: number, index: number) => boolean): Uint8Array;
    /** Percorre os bytes da esquerda para a direita acumulando um valor, e o devolve. */
    reduce<U>(callback: (total: U, value: number, index: number) => U, initial: U): U;
    /** Chama a função para cada byte e não devolve nada. */
    forEach(callback: (value: number, index: number) => void): void;
    /** Devolve o índice do primeiro byte para o qual a função devolve verdadeiro, ou -1 quando não há. */
    findIndex(predicate: (value: number, index: number) => boolean): number;
    /** Diz se a função devolve verdadeiro para pelo menos um byte. */
    some(predicate: (value: number, index: number) => boolean): boolean;
    /** Diz se a função devolve verdadeiro para todos os bytes. Sem nenhum byte, a resposta é `true`. */
    every(predicate: (value: number, index: number) => boolean): boolean;
    /** Inverte a ordem dos bytes no próprio array e o devolve. */
    reverse(): Uint8Array;
    /** Percorre os pares de índice e byte. */
    entries(): IterableIterator<[number, number]>;
}

/** Lê e escreve números de vários tamanhos num bloco de bytes. Sem `littleEndian`, o byte mais significativo vem primeiro (big-endian), a ordem da rede. */
interface DataView {
    /** O bloco de memória que esta vista lê e escreve. */
    readonly buffer: ArrayBuffer;
    /** Quantos bytes a vista alcança. */
    readonly byteLength: number;
    /** Onde a vista começa dentro de `buffer`. */
    readonly byteOffset: number;
    /** Lê o byte em `offset` como inteiro com sinal (-128 a 127). Depois do fim lança RangeError. */
    getInt8(offset: number): number;
    /** Lê o byte em `offset` como inteiro sem sinal (0 a 255). Depois do fim lança RangeError. */
    getUint8(offset: number): number;
    /** Lê os 2 bytes em `offset` como inteiro com sinal (-32768 a 32767). É big-endian, a não ser que `littleEndian` seja `true`, e depois do fim lança RangeError. */
    getInt16(offset: number, littleEndian?: boolean): number;
    /** Lê os 2 bytes em `offset` como inteiro sem sinal (0 a 65535). É big-endian, a não ser que `littleEndian` seja `true`, e depois do fim lança RangeError. */
    getUint16(offset: number, littleEndian?: boolean): number;
    /** Lê os 4 bytes em `offset` como inteiro com sinal. É big-endian, a não ser que `littleEndian` seja `true`, e depois do fim lança RangeError. */
    getInt32(offset: number, littleEndian?: boolean): number;
    /** Lê os 4 bytes em `offset` como inteiro sem sinal. É big-endian, a não ser que `littleEndian` seja `true`, e depois do fim lança RangeError. */
    getUint32(offset: number, littleEndian?: boolean): number;
    /** Lê os 4 bytes em `offset` como número de ponto flutuante de 32 bits. É big-endian, a não ser que `littleEndian` seja `true`. */
    getFloat32(offset: number, littleEndian?: boolean): number;
    /** Lê os 8 bytes em `offset` como número de ponto flutuante de 64 bits, o formato dos números do JavaScript. É big-endian, a não ser que `littleEndian` seja `true`. */
    getFloat64(offset: number, littleEndian?: boolean): number;
    /** Lê os 8 bytes em `offset` como inteiro com sinal. Devolve um `bigint`, que não se mistura com número nas contas. */
    getBigInt64(offset: number, littleEndian?: boolean): bigint;
    /** Lê os 8 bytes em `offset` como inteiro sem sinal. Devolve um `bigint`, que não se mistura com número nas contas. */
    getBigUint64(offset: number, littleEndian?: boolean): bigint;
    /** Escreve `value` no byte em `offset`. Guarda só os 8 bits mais baixos. */
    setInt8(offset: number, value: number): void;
    /** Escreve `value` no byte em `offset`. Guarda só os 8 bits mais baixos. */
    setUint8(offset: number, value: number): void;
    /** Escreve `value` em 2 bytes a partir de `offset`, em big-endian, a não ser que `littleEndian` seja `true`. Guarda só os 16 bits mais baixos. */
    setInt16(offset: number, value: number, littleEndian?: boolean): void;
    /** Escreve `value` em 2 bytes a partir de `offset`, em big-endian, a não ser que `littleEndian` seja `true`. Guarda só os 16 bits mais baixos. */
    setUint16(offset: number, value: number, littleEndian?: boolean): void;
    /** Escreve `value` em 4 bytes a partir de `offset`, em big-endian, a não ser que `littleEndian` seja `true`. Guarda só os 32 bits mais baixos. */
    setInt32(offset: number, value: number, littleEndian?: boolean): void;
    /** Escreve `value` em 4 bytes a partir de `offset`, em big-endian, a não ser que `littleEndian` seja `true`. Guarda só os 32 bits mais baixos. */
    setUint32(offset: number, value: number, littleEndian?: boolean): void;
    /** Escreve `value` em 4 bytes a partir de `offset`, em ponto flutuante de 32 bits, o que o arredonda para uns 7 algarismos. É big-endian, a não ser que `littleEndian` seja `true`. */
    setFloat32(offset: number, value: number, littleEndian?: boolean): void;
    /** Escreve `value` em 8 bytes a partir de `offset`, em ponto flutuante de 64 bits, sem perder nada. É big-endian, a não ser que `littleEndian` seja `true`. */
    setFloat64(offset: number, value: number, littleEndian?: boolean): void;
    /** Escreve um `bigint` com sinal em 8 bytes a partir de `offset`. Um número comum lança TypeError; converta com `BigInt(n)`. */
    setBigInt64(offset: number, value: bigint, littleEndian?: boolean): void;
    /** Escreve um `bigint` sem sinal em 8 bytes a partir de `offset`. Um número comum lança TypeError; converta com `BigInt(n)`. */
    setBigUint64(offset: number, value: bigint, littleEndian?: boolean): void;
}

/** Um erro, para lançar com `throw` e pegar com `catch`. */
interface Error {
    /** O tipo do erro, como `"Error"` ou `"TypeError"`. */
    name: string;
    /** O texto passado ao criar o erro. */
    message: string;
    /** A cadeia de chamadas até o ponto do erro, como texto. O formato muda de um motor para outro. */
    stack?: string;
    /** O erro original, quando este foi criado com `new Error(mensagem, { cause })`. */
    cause?: unknown;
    /** Devolve o nome e a mensagem juntos: `"Error: a mensagem"`. */
    toString(): string;
}

/** Um valor que vai ficar pronto depois. Dentro de uma função `async`, `await` espera por ele. */
interface Promise<T> {
    /** Chama a função com o valor quando ele fica pronto, sempre depois que o código atual termina. Devolve uma promise nova com o resultado da função. */
    then<U>(callback: (value: T) => U | Promise<U>): Promise<U>;
    /** Chama a função quando a promise falha. Devolve uma promise nova, que dá certo com o que a função devolver. */
    catch<U>(callback: (error: any) => U | Promise<U>): Promise<T | U>;
    /** Chama a função no fim, tenha dado certo ou não. O valor ou o erro passa adiante sem mudar. */
    finally(callback: () => void): Promise<T>;
}

interface Math {
    /** O número pi, cerca de 3,14159. Em radianos, meia volta é `Math.PI`. */
    readonly PI: number;
    /** A base dos logaritmos naturais, cerca de 2,71828. */
    readonly E: number;
    /** A raiz quadrada de 2, cerca de 1,41421. */
    readonly SQRT2: number;
    /** Devolve o número sem o sinal. */
    abs(x: number): number;
    /** Devolve 1 para um número positivo, -1 para um negativo e 0 para zero. */
    sign(x: number): number;
    /** Arredonda para baixo, para o inteiro menor: `Math.floor(-1.5)` é -2. */
    floor(x: number): number;
    /** Arredonda para cima, para o inteiro maior: `Math.ceil(1.2)` é 2. */
    ceil(x: number): number;
    /** Arredonda para o inteiro mais próximo. O meio vai para cima, então `Math.round(-2.5)` é -2. */
    round(x: number): number;
    /** Corta a parte decimal: `Math.trunc(-1.5)` é -1, enquanto `floor` dá -2. */
    trunc(x: number): number;
    /** Devolve o maior dos números. Sem nenhum número, devolve `-Infinity`; para um array, use `Math.max(...lista)`. */
    max(...values: number[]): number;
    /** Devolve o menor dos números. Sem nenhum número, devolve `Infinity`; para um array, use `Math.min(...lista)`. */
    min(...values: number[]): number;
    /** Devolve `base` elevado a `exponent`. O operador `**` faz o mesmo. */
    pow(base: number, exponent: number): number;
    /** Devolve a raiz quadrada. Para um número negativo, devolve `NaN`. */
    sqrt(x: number): number;
    /** Devolve a raiz cúbica, que também existe para números negativos. */
    cbrt(x: number): number;
    /** Devolve a raiz quadrada da soma dos quadrados: o comprimento de um vetor. `Math.hypot(3, 4)` é 5. */
    hypot(...values: number[]): number;
    /** Devolve o seno de um ângulo em radianos. Para graus, multiplique antes por `Math.PI / 180`. */
    sin(radians: number): number;
    /** Devolve o cosseno de um ângulo em radianos. Para graus, multiplique antes por `Math.PI / 180`. */
    cos(radians: number): number;
    /** Devolve a tangente de um ângulo em radianos. Para graus, multiplique antes por `Math.PI / 180`. */
    tan(radians: number): number;
    /** Devolve o ângulo, em radianos, cujo seno é `x`. Fora de -1 a 1, devolve `NaN`. */
    asin(x: number): number;
    /** Devolve o ângulo, em radianos, cujo cosseno é `x`. Fora de -1 a 1, devolve `NaN`. */
    acos(x: number): number;
    /** Devolve o ângulo, em radianos, cuja tangente é `x`. Para o ângulo de um ponto, use `atan2`, que sabe o quadrante. */
    atan(x: number): number;
    /** Devolve o ângulo do ponto (x, y), de -PI a PI. O `y` vem primeiro. */
    atan2(y: number, x: number): number;
    /** Devolve `Math.E` elevado a `x`. */
    exp(x: number): number;
    /** Devolve o logaritmo natural, na base `Math.E`. Para a base 10, use `log10`. */
    log(x: number): number;
    /** Devolve o logaritmo na base 2: `Math.log2(8)` é 3. */
    log2(x: number): number;
    /** Devolve o logaritmo na base 10: `Math.log10(1000)` é 3. */
    log10(x: number): number;
    /** Devolve um número aleatório de 0 a 1, sem incluir o 1. Para um inteiro de 0 a n-1, use `Math.floor(Math.random() * n)`. */
    random(): number;
    /** Multiplica como inteiros de 32 bits e guarda só os 32 bits mais baixos, com sinal. Serve em funções de hash, em que `*` perderia bits. */
    imul(a: number, b: number): number;
    /** Devolve quantos bits zero vêm antes do primeiro 1, em 32 bits: `Math.clz32(1)` é 31. */
    clz32(x: number): number;
    /** Arredonda para o número mais próximo que cabe em ponto flutuante de 32 bits. */
    fround(x: number): number;
}
/** Funções e constantes matemáticas. */
declare var Math: Math;

interface JSON {
    /** Transforma um texto JSON em valor. Um texto inválido lança SyntaxError. */
    parse(text: string): any;
    /** Transforma um valor em texto JSON; `space` põe recuo. Propriedades `undefined` ou com função somem, e `NaN` vira `null`. */
    stringify(value: any, replacer?: any, space?: number | string): string;
}
/** Converte entre valores e texto JSON. */
declare var JSON: JSON;

interface NumberConstructor {
    /** A distância entre 1 e o próximo número representável. Ajuda a comparar resultados com casas decimais. */
    readonly EPSILON: number;
    /** O maior inteiro até o qual nenhum se perde: 9007199254740991, ou 2^53 - 1. */
    readonly MAX_SAFE_INTEGER: number;
    /** O menor inteiro até o qual nenhum se perde: -9007199254740991. */
    readonly MIN_SAFE_INTEGER: number;
    /** O maior número que existe, cerca de 1,8e308. Acima dele vem `Infinity`. */
    readonly MAX_VALUE: number;
    /** O menor número maior que zero, cerca de 5e-324. Não é o mais negativo, que é `-Number.MAX_VALUE`. */
    readonly MIN_VALUE: number;
    /** O valor `Infinity`, maior que qualquer número. */
    readonly POSITIVE_INFINITY: number;
    /** O valor `-Infinity`, menor que qualquer número. */
    readonly NEGATIVE_INFINITY: number;
    /** O resultado de uma conta que não dá um número. `NaN === NaN` é `false`; para testar, use `Number.isNaN`. */
    readonly NaN: number;
    /** Diz se o valor é um número que não seja `NaN` nem infinito. Não converte texto: `"5"` dá `false`. */
    isFinite(value: unknown): boolean;
    /** Diz se o valor é um número sem parte decimal. `5.0` conta como inteiro. */
    isInteger(value: unknown): boolean;
    /** Diz se o valor é `NaN`, sem converter texto em número antes. */
    isNaN(value: unknown): boolean;
    /** Diz se o valor é um inteiro entre `MIN_SAFE_INTEGER` e `MAX_SAFE_INTEGER`, faixa em que nenhum se perde. */
    isSafeInteger(value: unknown): boolean;
    /** Lê um número no começo do texto e ignora o resto: `"3.5px"` dá 3.5. Sem número no começo, devolve `NaN`. */
    parseFloat(text: string): number;
    /** Lê um inteiro no começo do texto, na base `radix`, e ignora o resto: `"12px"` dá 12. Sem número no começo, devolve `NaN`. */
    parseInt(text: string, radix?: number): number;
}
/** Constantes e verificações de números. `Number(texto)` converte o texto inteiro ou dá `NaN`; um texto vazio dá 0. */
declare var Number: NumberConstructor;

interface StringConstructor {
    /** Devolve o texto formado por essas unidades UTF-16. Um emoji precisa de duas; com o code point dele, use `fromCodePoint`. */
    fromCharCode(...codes: number[]): string;
    /** Devolve o texto formado por esses code points, emojis incluídos. Um número que não é code point lança RangeError. */
    fromCodePoint(...codePoints: number[]): string;
}
/** Cria texto a partir de códigos. `String(valor)` converte qualquer valor em texto. */
declare var String: StringConstructor;

interface ArrayConstructor {
    /** Diz se o valor é um array. O `typeof` não ajuda aqui: ele dá `"object"`. */
    isArray(value: any): boolean;
    /** Cria um array a partir de um texto, um `Set`, um `Map` ou qualquer coisa que se possa percorrer, passando cada item por `callback`. `Array.from({ length: 3 }, (_, i) => i)` dá `[0, 1, 2]`. */
    from<T>(source: Iterable<T>, callback?: (value: T, index: number) => any): T[];
    /** Cria um array com esses itens. `Array.of(3)` dá `[3]`, enquanto `new Array(3)` cria três posições vazias. */
    of<T>(...items: T[]): T[];
}
/** Cria e reconhece arrays. */
declare var Array: ArrayConstructor;

interface ObjectConstructor {
    /** Devolve os nomes das propriedades do próprio objeto. Nomes que são números inteiros vêm primeiro, em ordem crescente. */
    keys(object: object): string[];
    /** Devolve os valores das propriedades do próprio objeto, na mesma ordem de `keys`. */
    values<T>(object: Record<string, T>): T[];
    /** Devolve os pares `[nome, valor]` do objeto, na mesma ordem de `keys`. Para um `Map`, use `mapa.entries()`. */
    entries<T>(object: Record<string, T>): [string, T][];
    /** Copia as propriedades dos outros para `target` e o devolve. Muda `target`; os objetos de dentro são compartilhados, não copiados. */
    assign<T>(target: T, ...sources: object[]): T;
    /** Impede mudanças no objeto e devolve o próprio objeto. Os objetos de dentro ainda podem mudar. */
    freeze<T>(object: T): T;
    /** Cria um objeto a partir de pares `[nome, valor]`, como os de um `Map`. É o contrário de `entries`. */
    fromEntries<T>(entries: Iterable<[string, T]>): Record<string, T>;
    /** Diz se a propriedade é do próprio objeto. O operador `in` conta também as herdadas, como `toString`. */
    hasOwn(object: object, key: string): boolean;
    /** Diz se os dois são o mesmo valor. Difere de `===` em dois casos: `NaN` é igual a `NaN`, e 0 é diferente de -0. */
    is(a: any, b: any): boolean;
}
/** Funções que listam, copiam e protegem as propriedades de um objeto. */
declare var Object: ObjectConstructor;

interface Uint8ArrayConstructor {
    /** Cria um `Uint8Array` com uma cópia dos números, passando cada um por `callback`. Caracteres que não são dígitos viram 0; para texto, passe por `charCodeAt`. */
    from(source: Iterable<number>, callback?: (value: number, index: number) => number): Uint8Array;
    /** Cria um `Uint8Array` com esses bytes. */
    of(...bytes: number[]): Uint8Array;
}
/** Cria listas de bytes. `new Uint8Array(4)` tem quatro zeros, e `new Uint8Array([4])` tem um byte só, 4. */
declare var Uint8Array: Uint8ArrayConstructor;

interface PromiseConstructor {
    /** Devolve uma promise que já deu certo com esse valor. */
    resolve<T>(value: T): Promise<T>;
    /** Devolve uma promise que já falhou com esse erro. */
    reject(reason: any): Promise<never>;
    /** Espera todas e entrega os valores na ordem da lista. Se uma falha, o resultado falha na hora. */
    all<T>(promises: Iterable<Promise<T>>): Promise<T[]>;
    /** Espera todas e nunca falha. Cada resultado tem `status`, e `value` ou `reason`. */
    allSettled<T>(promises: Iterable<Promise<T>>): Promise<any[]>;
    /** Segue a primeira que terminar, dando certo ou não. */
    race<T>(promises: Iterable<Promise<T>>): Promise<T>;
    /** Segue a primeira que der certo. Só falha quando todas falham. */
    any<T>(promises: Iterable<Promise<T>>): Promise<T>;
}
/** Cria e combina promises. */
declare var Promise: PromiseConstructor;

interface Console {
    /** Mostra os valores na saída dos testes, separados por espaços. Não devolve nada. */
    log(...values: any[]): void;
    /** Mostra os valores, igual a `log`. */
    info(...values: any[]): void;
    /** Mostra os valores marcados como aviso. */
    warn(...values: any[]): void;
    /** Mostra os valores marcados como erro. Não interrompe o código; quem interrompe é `throw`. */
    error(...values: any[]): void;
    /** Mostra os valores, igual a `log`. */
    debug(...values: any[]): void;
}
/** Mostra valores enquanto o código roda. */
declare var console: Console;
