# Edições por capítulo

Cada `cNN.mjs` exporta `edits`, uma lista de `{ find, replace, times }` aplicada ao `guide.html` depois das
listas de `../native.mjs`. É onde entra o que um capítulo ganhou depois da importação: teoria, exemplos, figuras
nativas e correções. `find` tem de aparecer exatamente `times` vezes (1 se omitido), ou a extração falha.

```js
export const edits = [
  {
    find: '<h3 id="c12-3">',
    replace: `<p>…</p>
<figure class="x-drawing" data-drawing="btree-insert" data-title="Uma inserção que divide a folha"><figcaption>…</figcaption></figure>
<h3 id="c12-3">`,
  },
];
```

Depois de editar: `node tools/sql/extract.mjs`, a tradução em `../translations/en/guide/cNN.json` e
`node tools/sql/i18n.mjs build` e `check`.
