// Testes da cascata. declaredIn dá o que a cascata guardou para o elemento com esse id ("—"
// quando nenhuma regra o declara); computedIn dá o estilo computado dele, computando antes cada
// ancestral. As cores aparecem como rgb(), os comprimentos em pixels.

test("Especificidade primeiro, depois a ordem", (t, P) => {
  const names = ['color'];
  t.expect("cascata de #a em '<style>p { color: red } p { color: blue }</style><p id=a>t'", () => declaredIn(P, '<style>p { color: red } p { color: blue }</style><p id=a>t', 'a', names), ['color: blue']);
  t.expect("cascata de #a em '<style>.x { color: green } p { color: blue }</style><p id=a class=x>t'", () => declaredIn(P, '<style>.x { color: green } p { color: blue }</style><p id=a class=x>t', 'a', names), ['color: green']);
  t.expect("cascata de #a em '<style>#a { color: teal } p.x { color: navy }</style><p id=a class=x>t'", () => declaredIn(P, '<style>#a { color: teal } p.x { color: navy }</style><p id=a class=x>t', 'a', names), ['color: teal']);
  t.expect("cascata de #a em '<style>div p { color: red } p { color: blue }</style><div><p id=a>t</div>'", () => declaredIn(P, '<style>div p { color: red } p { color: blue }</style><div><p id=a>t</div>', 'a', names), ['color: red']);
  t.expect("cascata de #a em '<style>p { color: red }</style><p id=a>t<style>p { color: navy }</style>'", () => declaredIn(P, '<style>p { color: red }</style><p id=a>t<style>p { color: navy }</style>', 'a', names), ['color: navy']);
  t.expect("cascata de #a em '<style>p, #a { color: red } .x { color: blue }</style><p id=a class=x>t'", () => declaredIn(P, '<style>p, #a { color: red } .x { color: blue }</style><p id=a class=x>t', 'a', names), ['color: red']);
  t.expect("cascata de #a em '<style>#a { color: red } .x.x.x.x.x.x.x.x.x.x.x { color: blue }</style><p id=a class=x>t'", () => declaredIn(P, '<style>#a { color: red } .x.x.x.x.x.x.x.x.x.x.x { color: blue }</style><p id=a class=x>t', 'a', names), ['color: red']);
  t.expect("cascata de #a em '<style>p:bogus, p { color: red }</style><p id=a>t'", () => declaredIn(P, '<style>p:bogus, p { color: red }</style><p id=a>t', 'a', names), ['color: —']);
  t.expect("cascata de #a em '<style>p:bogus { color: red } p { color: blue }</style><p id=a>t'", () => declaredIn(P, '<style>p:bogus { color: red } p { color: blue }</style><p id=a>t', 'a', names), ['color: blue']);
  t.expect("cascata de #a em '<style>p, p.x { color: red } .x { color: blue }</style><p id=a class=x>t'", () => declaredIn(P, '<style>p, p.x { color: red } .x { color: blue }</style><p id=a class=x>t', 'a', names), ['color: red']);
  t.expect("cascata de #a em '<style>.x, p.x { color: red } .x { color: blue }</style><p id=a class=x>t'", () => declaredIn(P, '<style>.x, p.x { color: red } .x { color: blue }</style><p id=a class=x>t', 'a', names), ['color: red']);
  t.expect("cascade of #a in '<style>p { color: green } p { color: red }</style><p id=a>t<style>p { color: blue }</style>'", () => declaredIn(P, '<style>p { color: green } p { color: red }</style><p id=a>t<style>p { color: blue }</style>', 'a', names), ['color: blue']);
});

test("Origens e !important", (t, P) => {
  const names = ['display', 'color', 'margin-top'];
  t.expect("cascata de #a em '<p id=a style=\"margin-top: 3px\">t'", () => declaredIn(P, '<p id=a style="margin-top: 3px">t', 'a', names), ['display: block', 'color: —', 'margin-top: 3px']);
  t.expect("cascata de #a em '<style>#a { color: red }</style><p id=a style=\"color: blue\">t'", () => declaredIn(P, '<style>#a { color: red }</style><p id=a style="color: blue">t', 'a', names), ['display: block', 'color: blue', 'margin-top: 1em']);
  t.expect("cascata de #a em '<style>p { color: red !important }</style><p id=a style=\"color: blue\">t'", () => declaredIn(P, '<style>p { color: red !important }</style><p id=a style="color: blue">t', 'a', names), ['display: block', 'color: red', 'margin-top: 1em']);
  t.expect("cascata de #a em '<style>p { color: red !important } #a { color: blue }</style><p id=a>t'", () => declaredIn(P, '<style>p { color: red !important } #a { color: blue }</style><p id=a>t', 'a', names), ['display: block', 'color: red', 'margin-top: 1em']);
  t.expect("cascata de #a em '<style>p { display: inline }</style><p id=a>t'", () => declaredIn(P, '<style>p { display: inline }</style><p id=a>t', 'a', names), ['display: inline', 'color: —', 'margin-top: 1em']);
  t.expect("cascata de #a em '<style>#a { color: red !important }</style><p id=a style=\"color: blue !important\">t'", () => declaredIn(P, '<style>#a { color: red !important }</style><p id=a style="color: blue !important">t', 'a', names), ['display: block', 'color: blue', 'margin-top: 1em']);
  t.expect("cascata de #a em '<style>#a { color: red !important }</style><p id=a style=\"color: blue !important\">t', com a folha do navegador 'p { color: green !important; display: block }'", () => declaredUnder(P, 'p { color: green !important; display: block }', '<style>#a { color: red !important }</style><p id=a style="color: blue !important">t', 'a', names), ['display: block', 'color: green', 'margin-top: —']);
  t.expect("cascata de #a em '<style>p { color: red }</style><p id=a>t', com a folha do navegador 'p { color: green; display: block }'", () => declaredUnder(P, 'p { color: green; display: block }', '<style>p { color: red }</style><p id=a>t', 'a', names), ['display: block', 'color: red', 'margin-top: —']);
  t.expect("cascade of #a in '<style>p { margin: 0 !important } #a { margin: 9px }</style><p id=a>t'", () => declaredIn(P, '<style>p { margin: 0 !important } #a { margin: 9px }</style><p id=a>t', 'a', names), ['display: block', 'color: —', 'margin-top: 0']);
  t.expect("cascade of #a in '<style>p { color: red }</style><p id=a>t', with the browser sheet '#a { color: green; display: block }'", () => declaredUnder(P, '#a { color: green; display: block }', '<style>p { color: red }</style><p id=a>t', 'a', names), ['display: block', 'color: red', 'margin-top: —']);
});

test("Um valor que a propriedade não aceita é pulado", (t, P) => {
  const names = ['display', 'color', 'margin-top', 'width', 'height'];
  t.expect("cascata de #a em '<style>p { color: blue } p { color: 12px }</style><p id=a>t'", () => declaredIn(P, '<style>p { color: blue } p { color: 12px }</style><p id=a>t', 'a', names), ['display: block', 'color: blue', 'margin-top: 1em', 'width: —', 'height: —']);
  t.expect("cascata de #a em '<style>p { margin-top: 5px } p { margin-top: big }</style><p id=a>t'", () => declaredIn(P, '<style>p { margin-top: 5px } p { margin-top: big }</style><p id=a>t', 'a', names), ['display: block', 'color: —', 'margin-top: 5px', 'width: —', 'height: —']);
  t.expect("cascata de #a em '<style>p { width: 50%; height: 50% }</style><p id=a>t'", () => declaredIn(P, '<style>p { width: 50%; height: 50% }</style><p id=a>t', 'a', names), ['display: block', 'color: —', 'margin-top: 1em', 'width: 50%', 'height: —']);
  t.expect("cascata de #a em '<style>p { display: blok }</style><p id=a>t'", () => declaredIn(P, '<style>p { display: blok }</style><p id=a>t', 'a', names), ['display: block', 'color: —', 'margin-top: 1em', 'width: —', 'height: —']);
});

test("Atalhos viram propriedades longas", (t, P) => {
  const names = ['margin-top', 'margin-right', 'margin-bottom', 'margin-left'];
  t.expect("cascata de #a em '<p id=a style=\"margin: 1px\">t'", () => declaredIn(P, '<p id=a style="margin: 1px">t', 'a', names), ['margin-top: 1px', 'margin-right: 1px', 'margin-bottom: 1px', 'margin-left: 1px']);
  t.expect("cascata de #a em '<p id=a style=\"margin: 1px 2px\">t'", () => declaredIn(P, '<p id=a style="margin: 1px 2px">t', 'a', names), ['margin-top: 1px', 'margin-right: 2px', 'margin-bottom: 1px', 'margin-left: 2px']);
  t.expect("cascata de #a em '<p id=a style=\"margin: 1px 2px 3px\">t'", () => declaredIn(P, '<p id=a style="margin: 1px 2px 3px">t', 'a', names), ['margin-top: 1px', 'margin-right: 2px', 'margin-bottom: 3px', 'margin-left: 2px']);
  t.expect("cascata de #a em '<p id=a style=\"margin: 1px 2px 3px 4px\">t'", () => declaredIn(P, '<p id=a style="margin: 1px 2px 3px 4px">t', 'a', names), ['margin-top: 1px', 'margin-right: 2px', 'margin-bottom: 3px', 'margin-left: 4px']);
  t.expect("cascata de #a em '<p id=a style=\"margin: 1px 2px 3px 4px 5px\">t'", () => declaredIn(P, '<p id=a style="margin: 1px 2px 3px 4px 5px">t', 'a', names), ['margin-top: 1em', 'margin-right: —', 'margin-bottom: 1em', 'margin-left: —']);
});

test("border e font", (t, P) => {
  const names = ['border-top-width', 'border-top-style', 'border-left-color', 'font-style', 'font-weight', 'font-size', 'line-height', 'font-family'];
  t.expect("cascata de #a em '<p id=a style=\"border: 2px solid red\">t'", () => declaredIn(P, '<p id=a style="border: 2px solid red">t', 'a', names), ['border-top-width: 2px', 'border-top-style: solid', 'border-left-color: red', 'font-style: —', 'font-weight: —', 'font-size: —', 'line-height: —', 'font-family: —']);
  t.expect("cascata de #a em '<p id=a style=\"border: solid\">t'", () => declaredIn(P, '<p id=a style="border: solid">t', 'a', names), ['border-top-width: medium', 'border-top-style: solid', 'border-left-color: currentcolor', 'font-style: —', 'font-weight: —', 'font-size: —', 'line-height: —', 'font-family: —']);
  t.expect("cascata de #a em '<p id=a style=\"font: italic bold 12px/2 Georgia, serif\">t'", () => declaredIn(P, '<p id=a style="font: italic bold 12px/2 Georgia, serif">t', 'a', names), ['border-top-width: —', 'border-top-style: —', 'border-left-color: —', 'font-style: italic', 'font-weight: bold', 'font-size: 12px', 'line-height: 2', 'font-family: Georgia, serif']);
  t.expect("cascata de #a em '<p id=a style=\"font: 20px Verdana\">t'", () => declaredIn(P, '<p id=a style="font: 20px Verdana">t', 'a', names), ['border-top-width: —', 'border-top-style: —', 'border-left-color: —', 'font-style: normal', 'font-weight: normal', 'font-size: 20px', 'line-height: normal', 'font-family: Verdana']);
});

test("Herança", (t, P) => {
  const names = ['color', 'font-size', 'padding-left', 'margin-top'];
  t.expect("computeStyle de #a em '<div style=\"color: red; margin-top: 7px\"><p id=a>t</div>'", () => computedIn(P, '<div style="color: red; margin-top: 7px"><p id=a>t</div>', 'a', names), ['color: rgb(255, 0, 0)', 'font-size: 16', 'padding-left: 0', 'margin-top: 16']);
  t.expect("computeStyle de #a em '<div style=\"font-size: 20px; padding-left: 9px\"><span id=a>t</span></div>'", () => computedIn(P, '<div style="font-size: 20px; padding-left: 9px"><span id=a>t</span></div>', 'a', names), ['color: rgb(0, 0, 0)', 'font-size: 20', 'padding-left: 0', 'margin-top: 0']);
  t.expect("computeStyle de #a em '<div style=\"padding-left: 9px; color: red\"><p id=a style=\"padding-left: inherit; color: initial\">t</div>'", () => computedIn(P, '<div style="padding-left: 9px; color: red"><p id=a style="padding-left: inherit; color: initial">t</div>', 'a', names), ['color: rgb(0, 0, 0)', 'font-size: 16', 'padding-left: 9', 'margin-top: 16']);
  t.expect("computeStyle de #a em '<div style=\"padding-left: 9px; color: red\"><p id=a style=\"padding-left: INHERIT; color: Initial\">t</div>'", () => computedIn(P, '<div style="padding-left: 9px; color: red"><p id=a style="padding-left: INHERIT; color: Initial">t</div>', 'a', names), ['color: rgb(0, 0, 0)', 'font-size: 16', 'padding-left: 9', 'margin-top: 16']);
});

test('inherit e initial valem para qualquer propriedade', (t, P) => {
  const inner = ['background-color', 'width', 'margin-left', 'border-top-style', 'display'];
  t.expect("computeStyle of #a in '<div style=\"background-color: yellow; width: 50px; margin-left: 7px; border-style: solid\"><span id=a style=\"background-color: inherit; width: inherit; margin-left: inherit; border-style: inherit; display: inherit\">t</span></div>'", () => computedIn(P, '<div style="background-color: yellow; width: 50px; margin-left: 7px; border-style: solid"><span id=a style="background-color: inherit; width: inherit; margin-left: inherit; border-style: inherit; display: inherit">t</span></div>', 'a', inner), ['background-color: rgb(255, 255, 0)', 'width: 50', 'margin-left: 7', 'border-top-style: solid', 'display: block']);
  const text = ['font-size', 'margin-left', 'font-weight', 'line-height', 'text-align', 'display'];
  t.expect("computeStyle of #a in '<div style=\"font: bold 20px/2 Georgia; text-align: center\"><p id=a style=\"font-size: initial; margin-left: 1em; font-weight: initial; line-height: initial; text-align: initial; display: initial\">t</div>'", () => computedIn(P, '<div style="font: bold 20px/2 Georgia; text-align: center"><p id=a style="font-size: initial; margin-left: 1em; font-weight: initial; line-height: initial; text-align: initial; display: initial">t</div>', 'a', text), ['font-size: 16', 'margin-left: 16', 'font-weight: 400', 'line-height: normal', 'text-align: left', 'display: inline']);
});

test("em, % e o 1/64 de pixel", (t, P) => {
  const names = ['font-size', 'margin-top', 'margin-left', 'padding-top'];
  t.expect("computeStyle de #a em '<div style=\"font-size: 20px\"><p id=a style=\"font-size: 1.5em; margin-left: 1em\">t</div>'", () => computedIn(P, '<div style="font-size: 20px"><p id=a style="font-size: 1.5em; margin-left: 1em">t</div>', 'a', names), ['font-size: 30', 'margin-top: 30', 'margin-left: 30', 'padding-top: 0']);
  t.expect("computeStyle de #a em '<div style=\"font-size: 13px\"><p id=a style=\"font-size: 75%; padding-top: 0.3em\">t</div>'", () => computedIn(P, '<div style="font-size: 13px"><p id=a style="font-size: 75%; padding-top: 0.3em">t</div>', 'a', names), ['font-size: 9.75', 'margin-top: 9.75', 'margin-left: 0', 'padding-top: 2.921875']);
  t.expect("computeStyle de #a em '<h1 id=a>t</h1>'", () => computedIn(P, '<h1 id=a>t</h1>', 'a', names), ['font-size: 32', 'margin-top: 21.4375', 'margin-left: 0', 'padding-top: 0']);
  t.expect("computeStyle de #a em '<h6 id=a>t</h6>'", () => computedIn(P, '<h6 id=a>t</h6>', 'a', names), ['font-size: 10.72', 'margin-top: 24.96875', 'margin-left: 0', 'padding-top: 0']);
  t.expect("computeStyle de #a em '<p id=a style=\"font-size: 2EM; margin-left: 2EM\">t'", () => computedIn(P, '<p id=a style="font-size: 2EM; margin-left: 2EM">t', 'a', names), ['font-size: 32', 'margin-top: 32', 'margin-left: 64', 'padding-top: 0']);
  t.expect("computeStyle de #a em '<div style=\"font-size: 20px\"><p id=a style=\"font-size: 0; margin-left: 2em\">t</div>'", () => computedIn(P, '<div style="font-size: 20px"><p id=a style="font-size: 0; margin-left: 2em">t</div>', 'a', names), ['font-size: 0', 'margin-top: 0', 'margin-left: 0', 'padding-top: 0']);
});

test("auto, width e height", (t, P) => {
  const names = ['margin-left', 'margin-right', 'width', 'height'];
  t.expect("computeStyle de #a em '<p id=a style=\"width: 200px; margin: 0 auto\">t'", () => computedIn(P, '<p id=a style="width: 200px; margin: 0 auto">t', 'a', names), ['margin-left: auto', 'margin-right: auto', 'width: 200', 'height: auto']);
  t.expect("computeStyle de #a em '<p id=a style=\"width: 50%; height: 2em\">t'", () => computedIn(P, '<p id=a style="width: 50%; height: 2em">t', 'a', names), ['margin-left: 0', 'margin-right: 0', 'width: 50%', 'height: 32']);
  t.expect("computeStyle de #a em '<p id=a style=\"width: 10.99px; height: 3px\">t'", () => computedIn(P, '<p id=a style="width: 10.99px; height: 3px">t', 'a', names), ['margin-left: 0', 'margin-right: 0', 'width: 10.984375', 'height: 3']);
  t.expect("computeStyle de #a em '<div style=\"width: 10px\"><p id=a style=\"width: auto\">t</div>'", () => computedIn(P, '<div style="width: 10px"><p id=a style="width: auto">t</div>', 'a', names), ['margin-left: 0', 'margin-right: 0', 'width: auto', 'height: auto']);
});

test("Cores", (t, P) => {
  const names = ['color', 'background-color', 'border-top-color', 'border-top-width'];
  t.expect("computeStyle de #a em '<p id=a style=\"color: #36c; background-color: transparent; border: 1px solid\">t'", () => computedIn(P, '<p id=a style="color: #36c; background-color: transparent; border: 1px solid">t', 'a', names), ['color: rgb(51, 102, 204)', 'background-color: rgba(0, 0, 0, 0)', 'border-top-color: rgb(51, 102, 204)', 'border-top-width: 1']);
  t.expect("computeStyle de #a em '<p id=a style=\"color: NAVY; background-color: #ffcc00\">t'", () => computedIn(P, '<p id=a style="color: NAVY; background-color: #ffcc00">t', 'a', names), ['color: rgb(0, 0, 128)', 'background-color: rgb(255, 204, 0)', 'border-top-color: rgb(0, 0, 128)', 'border-top-width: 0']);
  t.expect("computeStyle de #a em '<p id=a style=\"color: red; color: #12345\">t'", () => computedIn(P, '<p id=a style="color: red; color: #12345">t', 'a', names), ['color: rgb(255, 0, 0)', 'background-color: rgba(0, 0, 0, 0)', 'border-top-color: rgb(255, 0, 0)', 'border-top-width: 0']);
  t.expect("computeStyle de #a em '<p id=a style=\"border-top: thick solid blue\">t'", () => computedIn(P, '<p id=a style="border-top: thick solid blue">t', 'a', names), ['color: rgb(0, 0, 0)', 'background-color: rgba(0, 0, 0, 0)', 'border-top-color: rgb(0, 0, 255)', 'border-top-width: 5']);
  t.expect("computeStyle de #a em '<div style=\"color: red\"><p id=a style=\"color: currentcolor; background-color: currentcolor\">t</div>'", () => computedIn(P, '<div style="color: red"><p id=a style="color: currentcolor; background-color: currentcolor">t</div>', 'a', names), ['color: rgb(255, 0, 0)', 'background-color: rgb(255, 0, 0)', 'border-top-color: rgb(255, 0, 0)', 'border-top-width: 0']);
  t.expect("computeStyle de #a em '<p id=a style=\"color: green; background-color: currentcolor\">t'", () => computedIn(P, '<p id=a style="color: green; background-color: currentcolor">t', 'a', names), ['color: rgb(0, 128, 0)', 'background-color: rgb(0, 128, 0)', 'border-top-color: rgb(0, 128, 0)', 'border-top-width: 0']);
});

test("Fontes", (t, P) => {
  const names = ['font-family', 'font-weight', 'font-style', 'line-height'];
  t.expect("computeStyle de #a em '<p id=a style=\"font-family: Verdana, serif\">t'", () => computedIn(P, '<p id=a style="font-family: Verdana, serif">t', 'a', names), ['font-family: Verdana', 'font-weight: 400', 'font-style: normal', 'line-height: normal']);
  t.expect("computeStyle de #a em '<p id=a style=\"font-family: NoSuchFont, sans-serif; font-style: italic\">t'", () => computedIn(P, '<p id=a style="font-family: NoSuchFont, sans-serif; font-style: italic">t', 'a', names), ['font-family: Helvetica', 'font-weight: 400', 'font-style: italic', 'line-height: normal']);
  t.expect("computeStyle de #a em '<p id=a style=\"font-family: NoSuchFont\">t'", () => computedIn(P, '<p id=a style="font-family: NoSuchFont">t', 'a', names), ['font-family: Times', 'font-weight: 400', 'font-style: normal', 'line-height: normal']);
  t.expect("computeStyle de #a em '<p>x <b id=a>t</b></p>'", () => computedIn(P, '<p>x <b id=a>t</b></p>', 'a', names), ['font-family: Times', 'font-weight: 700', 'font-style: normal', 'line-height: normal']);
  t.expect("computeStyle de #a em '<div style=\"font-weight: bold\"><b id=a>t</b></div>'", () => computedIn(P, '<div style="font-weight: bold"><b id=a>t</b></div>', 'a', names), ['font-family: Times', 'font-weight: 900', 'font-style: normal', 'line-height: normal']);
  t.expect("computeStyle de #a em '<p id=a style=\"font: 10px/150% Georgia\">t'", () => computedIn(P, '<p id=a style="font: 10px/150% Georgia">t', 'a', names), ['font-family: Georgia', 'font-weight: 400', 'font-style: normal', 'line-height: 15']);
  t.expect("computeStyle de #a em '<div style=\"line-height: 1.5\"><p id=a style=\"font-size: 10px\">t</div>'", () => computedIn(P, '<div style="line-height: 1.5"><p id=a style="font-size: 10px">t</div>', 'a', names), ['font-family: Times', 'font-weight: 400', 'font-style: normal', 'line-height: 1.5 × font-size']);
  t.expect("computeStyle de #a em '<p id=a style=\"font-family: verdana; font-weight: 700\">t'", () => computedIn(P, '<p id=a style="font-family: verdana; font-weight: 700">t', 'a', names), ['font-family: Verdana', 'font-weight: 700', 'font-style: normal', 'line-height: normal']);
  t.expect("computeStyle de #a em '<p id=a style=\"font-family: \\'Georgia\\', serif\">t'", () => computedIn(P, '<p id=a style="font-family: \'Georgia\', serif">t', 'a', names), ['font-family: Georgia', 'font-weight: 400', 'font-style: normal', 'line-height: normal']);
  t.expect("computeStyle de #a em '<b><span id=a style=\"font-weight: normal\">t</span></b>'", () => computedIn(P, '<b><span id=a style="font-weight: normal">t</span></b>', 'a', names), ['font-family: Times', 'font-weight: 400', 'font-style: normal', 'line-height: normal']);
  t.expect("computeStyle de #a em '<div style=\"font-family: Georgia\"><p id=a style=\"font-family: inherit; font-weight: BOLD\">t</div>'", () => computedIn(P, '<div style="font-family: Georgia"><p id=a style="font-family: inherit; font-weight: BOLD">t</div>', 'a', names), ['font-family: Georgia', 'font-weight: 700', 'font-style: normal', 'line-height: normal']);
  t.expect("computeStyle de #a em '<p id=a style=\"font-family: NoSuchFont, Sans-Serif, Georgia\">t'", () => computedIn(P, '<p id=a style="font-family: NoSuchFont, Sans-Serif, Georgia">t', 'a', names), ['font-family: Helvetica', 'font-weight: 400', 'font-style: normal', 'line-height: normal']);
  t.expect("computeStyle of #a in '<div style=\"line-height: 2\"><p id=a style=\"line-height: 0\">t</div>'", () => computedIn(P, '<div style="line-height: 2"><p id=a style="line-height: 0">t</div>', 'a', names), ['font-family: Times', 'font-weight: 400', 'font-style: normal', 'line-height: 0 × font-size']);
});

test("line-height em px, em e % vira pixels, num float de 32 bits", (t, P) => {
  const names = ['font-size', 'line-height'];
  t.expect("computeStyle de #a em '<div style=\"font-size: 10px\"><p id=a style=\"font-size: 20px; line-height: 1.5em\">t</div>'", () => computedIn(P, '<div style="font-size: 10px"><p id=a style="font-size: 20px; line-height: 1.5em">t</div>', 'a', names), ['font-size: 20', 'line-height: 30']);
  t.expect("computeStyle de #a em '<p id=a style=\"line-height: 20.1px\">t'", () => computedIn(P, '<p id=a style="line-height: 20.1px">t', 'a', names), ['font-size: 16', 'line-height: 20.100000381469727']);
  t.expect("computeStyle de #a em '<p id=a style=\"line-height: 110%\">t'", () => computedIn(P, '<p id=a style="line-height: 110%">t', 'a', names), ['font-size: 16', 'line-height: 17.600000381469727']);
  t.expect("computeStyle de #a em '<div style=\"line-height: 110%\"><p id=a style=\"font-size: 32px\">t</div>'", () => computedIn(P, '<div style="line-height: 110%"><p id=a style="font-size: 32px">t</div>', 'a', names), ['font-size: 32', 'line-height: 17.600000381469727']);
  t.expect("computeStyle de #a em '<p id=a style=\"font-size: 20px; line-height: 2EM\">t'", () => computedIn(P, '<p id=a style="font-size: 20px; line-height: 2EM">t', 'a', names), ['font-size: 20', 'line-height: 40']);
});

test("Palavras-chave em maiúsculas ou minúsculas, e text-align", (t, P) => {
  const names = ['display', 'text-align', 'font-style', 'border-top-style', 'border-top-width'];
  t.expect("computeStyle de #a em '<span id=a style=\"display: BLOCK; text-align: RIGHT; font-style: ITALIC; border-style: SOLID\">t</span>'", () => computedIn(P, '<span id=a style="display: BLOCK; text-align: RIGHT; font-style: ITALIC; border-style: SOLID">t</span>', 'a', names), ['display: block', 'text-align: right', 'font-style: italic', 'border-top-style: solid', 'border-top-width: 3']);
  t.expect("computeStyle de #a em '<div style=\"text-align: center\"><p id=a>t</div>'", () => computedIn(P, '<div style="text-align: center"><p id=a>t</div>', 'a', names), ['display: block', 'text-align: center', 'font-style: normal', 'border-top-style: none', 'border-top-width: 0']);
  t.expect("computeStyle of #a in '<div style=\"line-height: 2; font-weight: bold\"><p id=a style=\"line-height: NORMAL; font-weight: BOLDER; margin-left: AUTO; width: AUTO; border: THIN solid\">t</div>'", () => computedIn(P, '<div style="line-height: 2; font-weight: bold"><p id=a style="line-height: NORMAL; font-weight: BOLDER; margin-left: AUTO; width: AUTO; border: THIN solid">t</div>', 'a', ['line-height', 'font-weight', 'margin-left', 'width', 'border-top-width']), ['line-height: normal', 'font-weight: 900', 'margin-left: auto', 'width: auto', 'border-top-width: 1']);
});

test("Bordas sem estilo, e display", (t, P) => {
  const names = ['display', 'border-top-width', 'border-left-width'];
  t.expect("computeStyle de #a em '<p id=a style=\"border-top-width: 5px\">t'", () => computedIn(P, '<p id=a style="border-top-width: 5px">t', 'a', names), ['display: block', 'border-top-width: 0', 'border-left-width: 0']);
  t.expect("computeStyle de #a em '<p id=a style=\"border-style: solid\">t'", () => computedIn(P, '<p id=a style="border-style: solid">t', 'a', names), ['display: block', 'border-top-width: 3', 'border-left-width: 3']);
  t.expect("computeStyle de #a em '<p id=a style=\"border: thin solid; border-left-style: none\">t'", () => computedIn(P, '<p id=a style="border: thin solid; border-left-style: none">t', 'a', names), ['display: block', 'border-top-width: 1', 'border-left-width: 0']);
  t.expect("computeStyle de #a em '<p id=a style=\"border: THICK solid\">t'", () => computedIn(P, '<p id=a style="border: THICK solid">t', 'a', names), ['display: block', 'border-top-width: 5', 'border-left-width: 5']);
  t.expect("computeStyle de #a em '<p id=a style=\"display: none\">t'", () => computedIn(P, '<p id=a style="display: none">t', 'a', names), ['display: none', 'border-top-width: 0', 'border-left-width: 0']);
  t.expect("computeStyle de #a em '<span id=a>t</span>'", () => computedIn(P, '<span id=a>t</span>', 'a', names), ['display: inline', 'border-top-width: 0', 'border-left-width: 0']);
  t.expect("computeStyle de #a em '<div style=\"border: 5px solid red\"><p id=a style=\"border-style: solid; border-left-width: inherit; border-left-color: inherit\">t</div>'", () => computedIn(P, '<div style="border: 5px solid red"><p id=a style="border-style: solid; border-left-width: inherit; border-left-color: inherit">t</div>', 'a', ['border-left-width', 'border-left-color']), ['border-left-width: 5', 'border-left-color: rgb(255, 0, 0)']);
  t.expect("computeStyle de #a em '<div style=\"border: 5px solid red\"><p id=a style=\"border-style: solid; border-left-width: initial; border-left-color: initial\">t</div>'", () => computedIn(P, '<div style="border: 5px solid red"><p id=a style="border-style: solid; border-left-width: initial; border-left-color: initial">t</div>', 'a', ['border-left-width', 'border-left-color']), ['border-left-width: 3', 'border-left-color: rgb(0, 0, 0)']);
});

test("O estilo das páginas que o WebKit desenhou", (t, P) => {
  checkWebKitStyles(t, P, (pages, styles) => `os ${styles} valores computados das ${pages} páginas batem com o WebKit`);
});
