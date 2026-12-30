// Testes do layout de blocos. Cada bloco aparece com a caixa da borda, x,y e largura×altura,
// numa janela de 800 pixels, depois das caixas e linhas de referência.

test("Uma largura automática ocupa o contêiner", (t, P) => {
  t.expect("layoutBlock: '<p>x'", () => blocksIn(P, '<p>x'), ['html 0,0 800×50', 'body 8,16 784×18', 'p 8,16 784×18']);
  t.expect("layoutBlock: '<div style=\"padding: 10px; border: 2px solid\"><p>x</div>'", () => blocksIn(P, '<div style="padding: 10px; border: 2px solid"><p>x</div>'), ['html 0,0 800×90', 'body 8,8 784×74', 'div 8,8 784×74', 'p 20,36 760×18']);
  t.expect("layoutBlock: '<div style=\"margin: 0 30px\"><p>x</div>'", () => blocksIn(P, '<div style="margin: 0 30px"><p>x</div>'), ['html 0,0 800×50', 'body 8,16 784×18', 'div 38,16 724×18', 'p 38,16 724×18']);
  t.expect("layoutBlock: '<div style=\"margin-left: -20px\">x</div>'", () => blocksIn(P, '<div style="margin-left: -20px">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div -12,8 804×18']);
  t.expect("layoutBlock: '<div style=\"width: 10px\"><p style=\"margin: 0 20px\">x</p></div>'", () => blocksIn(P, '<div style="width: 10px"><p style="margin: 0 20px">x</p></div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 8,8 10×18', 'p 28,8 0×18']);
  t.expect("layoutBlock: '<div style=\"margin-left: auto\">x</div>'", () => blocksIn(P, '<div style="margin-left: auto">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 8,8 784×18']);
});

test("Uma largura fixa, e margens automáticas", (t, P) => {
  t.expect("layoutBlock: '<div style=\"width: 200px; margin: 0 auto\">x</div>'", () => blocksIn(P, '<div style="width: 200px; margin: 0 auto">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 300,8 200×18']);
  t.expect("layoutBlock: '<div style=\"width: 200px; margin-left: auto\">x</div>'", () => blocksIn(P, '<div style="width: 200px; margin-left: auto">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 592,8 200×18']);
  t.expect("layoutBlock: '<div style=\"width: 50%\">x</div>'", () => blocksIn(P, '<div style="width: 50%">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 8,8 392×18']);
  t.expect("layoutBlock: '<div style=\"width: 301px; padding: 0 10px; border: 5px solid; margin: 0 auto\">x</div>'", () => blocksIn(P, '<div style="width: 301px; padding: 0 10px; border: 5px solid; margin: 0 auto">x</div>'), ['html 0,0 800×44', 'body 8,8 784×28', 'div 234.5,8 331×28']);
  t.expect("layoutBlock: '<div style=\"width: 33.3%\">x</div>'", () => blocksIn(P, '<div style="width: 33.3%">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 8,8 261.063×18']);
  t.expect("layoutBlock: '<div style=\"width: 100.02px; margin: 0 auto\">x</div>'", () => blocksIn(P, '<div style="width: 100.02px; margin: 0 auto">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 349.984,8 100.016×18']);
  t.expect("layoutBlock: '<div style=\"width: 1000px; margin: 0 auto\">x</div>'", () => blocksIn(P, '<div style="width: 1000px; margin: 0 auto">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 8,8 1000×18']);
  t.expect("layoutBlock: '<div style=\"width: 200px; margin-left: auto; margin-right: 50px\">x</div>'", () => blocksIn(P, '<div style="width: 200px; margin-left: auto; margin-right: 50px">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 542,8 200×18']);
  t.expect("layoutBlock: '<div style=\"width: 900px; margin-left: auto; height: 10px\"></div>'", () => blocksIn(P, '<div style="width: 900px; margin-left: auto; height: 10px"></div>'), ['html 0,0 800×26', 'body 8,8 784×10', 'div 8,8 900×10']);
  t.expect("layoutBlock: '<div style=\"width: 784px; margin-left: auto; margin-right: 30px; height: 10px\"></div>'", () => blocksIn(P, '<div style="width: 784px; margin-left: auto; margin-right: 30px; height: 10px"></div>'), ['html 0,0 800×26', 'body 8,8 784×10', 'div 8,8 784×10']);
  t.expect("layoutBlock: '<div style=\"width: 783px; margin-left: auto; margin-right: 30px; height: 10px\"></div>'", () => blocksIn(P, '<div style="width: 783px; margin-left: auto; margin-right: 30px; height: 10px"></div>'), ['html 0,0 800×26', 'body 8,8 784×10', 'div -21,8 783×10']);
  t.expect("layoutBlock: '<div style=\"width: 760px; padding: 0 10px; border: 2px solid; margin-left: auto; margin-right: 5px; height: 10px\"></div>'", () => blocksIn(P, '<div style="width: 760px; padding: 0 10px; border: 2px solid; margin-left: auto; margin-right: 5px; height: 10px"></div>'), ['html 0,0 800×30', 'body 8,8 784×14', 'div 8,8 784×14']);
  t.expect("layoutBlock: '<div style=\"width: 120%; margin-left: auto; height: 10px\"></div>'", () => blocksIn(P, '<div style="width: 120%; margin-left: auto; height: 10px"></div>'), ['html 0,0 800×26', 'body 8,8 784×10', 'div 8,8 940.797×10']);
  t.expect("layoutBlock: '<div style=\"width: 0; height: 10px\"></div>'", () => blocksIn(P, '<div style="width: 0; height: 10px"></div>'), ['html 0,0 800×26', 'body 8,8 784×10', 'div 8,8 0×10']);
  t.expect("layoutBlock: '<div style=\"width: 200px; margin: auto\">x</div>'", () => blocksIn(P, '<div style="width: 200px; margin: auto">x</div>'), ['html 0,0 800×34', 'body 8,8 784×18', 'div 300,8 200×18']);
});

test("As margens com que o bloco fica", (t, P) => {
  t.expect("layoutBlock, margens: '<div style=\"width: 200px; margin: 5px auto 7px\">x</div>'", () => marginsIn(P, '<div style="width: 200px; margin: 5px auto 7px">x</div>'), ['html margin 0 0 0 0', 'body margin 8 8 8 8', 'div margin 5 292 7 292']);
  t.expect("layoutBlock, margens: '<div style=\"width: 200px; margin-left: auto; margin-right: 50px\">x</div>'", () => marginsIn(P, '<div style="width: 200px; margin-left: auto; margin-right: 50px">x</div>'), ['html margin 0 0 0 0', 'body margin 8 8 8 8', 'div margin 0 50 0 534']);
  t.expect("layoutBlock, margens: '<div style=\"width: 200px; margin-right: auto; margin-left: 50px\">x</div>'", () => marginsIn(P, '<div style="width: 200px; margin-right: auto; margin-left: 50px">x</div>'), ['html margin 0 0 0 0', 'body margin 8 8 8 8', 'div margin 0 534 0 50']);
  t.expect("layoutBlock, margens: '<div style=\"width: 900px; margin-left: auto; margin-right: 30px; height: 10px\"></div>'", () => marginsIn(P, '<div style="width: 900px; margin-left: auto; margin-right: 30px; height: 10px"></div>'), ['html margin 0 0 0 0', 'body margin 8 8 8 8', 'div margin 0 30 0 0']);
  t.expect("layoutBlock, margens: '<div style=\"width: 900px; margin-right: auto; margin-left: 30px; height: 10px\"></div>'", () => marginsIn(P, '<div style="width: 900px; margin-right: auto; margin-left: 30px; height: 10px"></div>'), ['html margin 0 0 0 0', 'body margin 8 8 8 8', 'div margin 0 0 0 30']);
  t.expect("layoutBlock, margens: '<div style=\"width: 200px; margin-left: 10px; margin-right: 20px\">x</div>'", () => marginsIn(P, '<div style="width: 200px; margin-left: 10px; margin-right: 20px">x</div>'), ['html margin 0 0 0 0', 'body margin 8 8 8 8', 'div margin 0 20 0 10']);
  t.expect("layoutBlock, margins: '<div style=\"width: 200px; margin: auto\">x</div>'", () => marginsIn(P, '<div style="width: 200px; margin: auto">x</div>'), ['html margin 0 0 0 0', 'body margin 8 8 8 8', 'div margin 0 292 0 292']);
});

test("Altura", (t, P) => {
  t.expect("layoutBlock: '<div style=\"height: 50px\">x</div>'", () => blocksIn(P, '<div style="height: 50px">x</div>'), ['html 0,0 800×66', 'body 8,8 784×50', 'div 8,8 784×50']);
  t.expect("layoutBlock: '<div style=\"height: 50px; padding: 5px\">x</div>'", () => blocksIn(P, '<div style="height: 50px; padding: 5px">x</div>'), ['html 0,0 800×76', 'body 8,8 784×60', 'div 8,8 784×60']);
  t.expect("layoutBlock: '<div style=\"height: 0\"><p>x</div><p>y'", () => blocksIn(P, '<div style="height: 0"><p>x</div><p>y'), ['html 0,0 800×66', 'body 8,16 784×34', 'div 8,16 784×0', 'p 8,16 784×18', 'p 8,32 784×18']);
  t.expect("layoutBlock: '<div><div><p>x</div></div>'", () => blocksIn(P, '<div><div><p>x</div></div>'), ['html 0,0 800×50', 'body 8,16 784×18', 'div 8,16 784×18', 'div 8,16 784×18', 'p 8,16 784×18']);
});

test("As margens entre irmãos colapsam", (t, P) => {
  t.expect("layoutBlock: '<p>a<p>b'", () => blocksIn(P, '<p>a<p>b'), ['html 0,0 800×84', 'body 8,16 784×52', 'p 8,16 784×18', 'p 8,50 784×18']);
  t.expect("layoutBlock: '<p style=\"margin-bottom: 30px\">a<p style=\"margin-top: 10px\">b'", () => blocksIn(P, '<p style="margin-bottom: 30px">a<p style="margin-top: 10px">b'), ['html 0,0 800×98', 'body 8,16 784×66', 'p 8,16 784×18', 'p 8,64 784×18']);
  t.expect("layoutBlock: '<p style=\"margin-bottom: -10px\">a<p>b'", () => blocksIn(P, '<p style="margin-bottom: -10px">a<p>b'), ['html 0,0 800×74', 'body 8,16 784×42', 'p 8,16 784×18', 'p 8,40 784×18']);
  t.expect("layoutBlock: '<h1>a</h1><p>b'", () => blocksIn(P, '<h1>a</h1><p>b'), ['html 0,0 800×113.875', 'body 8,21.438 784×76.438', 'h1 8,21.438 784×37', 'p 8,79.875 784×18']);
});

test("Um pai e o primeiro e o último filho", (t, P) => {
  t.expect("layoutBlock: '<div><p>a</div>'", () => blocksIn(P, '<div><p>a</div>'), ['html 0,0 800×50', 'body 8,16 784×18', 'div 8,16 784×18', 'p 8,16 784×18']);
  t.expect("layoutBlock: '<div style=\"padding-top: 1px\"><p>a</div>'", () => blocksIn(P, '<div style="padding-top: 1px"><p>a</div>'), ['html 0,0 800×59', 'body 8,8 784×35', 'div 8,8 784×35', 'p 8,25 784×18']);
  t.expect("layoutBlock: '<div style=\"border-bottom: 1px solid\"><p>a</div><p>b'", () => blocksIn(P, '<div style="border-bottom: 1px solid"><p>a</div><p>b'), ['html 0,0 800×101', 'body 8,16 784×69', 'div 8,16 784×35', 'p 8,16 784×18', 'p 8,67 784×18']);
  t.expect("layoutBlock: '<div style=\"margin-top: 5px\"><p style=\"margin-top: 20px\">a</div>'", () => blocksIn(P, '<div style="margin-top: 5px"><p style="margin-top: 20px">a</div>'), ['html 0,0 800×54', 'body 8,20 784×18', 'div 8,20 784×18', 'p 8,20 784×18']);
  t.expect("layoutBlock: '<div style=\"height: 40px\"><p>a</div><p>b'", () => blocksIn(P, '<div style="height: 40px"><p>a</div><p>b'), ['html 0,0 800×106', 'body 8,16 784×74', 'div 8,16 784×40', 'p 8,16 784×18', 'p 8,72 784×18']);
  t.expect("layoutBlock: '<div style=\"height: 40px\"><p style=\"margin-bottom: 50px\">a</div><p>b'", () => blocksIn(P, '<div style="height: 40px"><p style="margin-bottom: 50px">a</div><p>b'), ['html 0,0 800×106', 'body 8,16 784×74', 'div 8,16 784×40', 'p 8,16 784×18', 'p 8,72 784×18']);
  t.expect("layoutBlock: '<div><p>a</p><div style=\"margin-bottom: 40px\"></div></div><p>b'", () => blocksIn(P, '<div><p>a</p><div style="margin-bottom: 40px"></div></div><p>b'), ['html 0,0 800×108', 'body 8,16 784×76', 'div 8,16 784×18', 'p 8,16 784×18', 'div 8,50 784×0', 'p 8,74 784×18']);
  t.expect("layoutBlock: '<div><p style=\"margin-bottom: 50px\">a</p><div></div></div><p>b'", () => blocksIn(P, '<div><p style="margin-bottom: 50px">a</p><div></div></div><p>b'), ['html 0,0 800×118', 'body 8,16 784×86', 'div 8,16 784×18', 'p 8,16 784×18', 'div 8,84 784×0', 'p 8,84 784×18']);
});

test("A margem positiva e a negativa viajam separadas", (t, P) => {
  t.expect("layoutBlock: '<div style=\"margin-bottom: 30px\">a</div><div style=\"margin-top: 20px\"><p style=\"margin-top: -10px\">b</p></div>'", () => blocksIn(P, '<div style="margin-bottom: 30px">a</div><div style="margin-top: 20px"><p style="margin-top: -10px">b</p></div>'), ['html 0,0 800×80', 'body 8,8 784×56', 'div 8,8 784×18', 'div 8,46 784×18', 'p 8,46 784×18']);
  t.expect("layoutBlock: '<div style=\"margin-top: 30px\"><div style=\"margin-top: 20px\"><p style=\"margin-top: -10px\">b</p></div></div>'", () => blocksIn(P, '<div style="margin-top: 30px"><div style="margin-top: 20px"><p style="margin-top: -10px">b</p></div></div>'), ['html 0,0 800×54', 'body 8,20 784×18', 'div 8,20 784×18', 'div 8,20 784×18', 'p 8,20 784×18']);
  t.expect("layoutBlock: '<div style=\"margin-bottom: 30px\"><div style=\"margin-bottom: 20px\"><p style=\"margin-bottom: -10px\">a</p></div></div><p style=\"margin: 0\">b</p>'", () => blocksIn(P, '<div style="margin-bottom: 30px"><div style="margin-bottom: 20px"><p style="margin-bottom: -10px">a</p></div></div><p style="margin: 0">b</p>'), ['html 0,0 800×80', 'body 8,16 784×56', 'div 8,16 784×18', 'div 8,16 784×18', 'p 8,16 784×18', 'p 8,54 784×18']);
  t.expect("layoutBlock: '<p style=\"margin-bottom: 30px\">a</p><div style=\"margin-top: 20px\"><div style=\"margin-top: -10px\"></div></div><p style=\"margin: 0\">b</p>'", () => blocksIn(P, '<p style="margin-bottom: 30px">a</p><div style="margin-top: 20px"><div style="margin-top: -10px"></div></div><p style="margin: 0">b</p>'), ['html 0,0 800×80', 'body 8,16 784×56', 'p 8,16 784×18', 'div 8,54 784×0', 'div 8,54 784×0', 'p 8,54 784×18']);
  t.expect("layoutBlock: '<p style=\"margin-bottom: 30px\">a</p><div style=\"margin-bottom: -10px\"><div style=\"margin-bottom: 20px\"></div></div><p style=\"margin: 0\">b</p>'", () => blocksIn(P, '<p style="margin-bottom: 30px">a</p><div style="margin-bottom: -10px"><div style="margin-bottom: 20px"></div></div><p style="margin: 0">b</p>'), ['html 0,0 800×80', 'body 8,16 784×56', 'p 8,16 784×18', 'div 8,64 784×0', 'div 8,64 784×0', 'p 8,54 784×18']);
});

test("Blocos vazios deixam as margens passarem", (t, P) => {
  t.expect("layoutBlock: '<p>a<div></div><p>b'", () => blocksIn(P, '<p>a<div></div><p>b'), ['html 0,0 800×84', 'body 8,16 784×52', 'p 8,16 784×18', 'div 8,50 784×0', 'p 8,50 784×18']);
  t.expect("layoutBlock: '<p>a<div style=\"margin: 40px 0\"></div><p>b'", () => blocksIn(P, '<p>a<div style="margin: 40px 0"></div><p>b'), ['html 0,0 800×108', 'body 8,16 784×76', 'p 8,16 784×18', 'div 8,74 784×0', 'p 8,74 784×18']);
  t.expect("layoutBlock: '<p>a<div style=\"padding: 1px\"></div><p>b'", () => blocksIn(P, '<p>a<div style="padding: 1px"></div><p>b'), ['html 0,0 800×102', 'body 8,16 784×70', 'p 8,16 784×18', 'div 8,50 784×2', 'p 8,68 784×18']);
  t.expect("layoutBlock: '<div><div></div><p>a</div>'", () => blocksIn(P, '<div><div></div><p>a</div>'), ['html 0,0 800×50', 'body 8,16 784×18', 'div 8,16 784×18', 'div 8,16 784×0', 'p 8,16 784×18']);
  t.expect("layoutBlock: '<p>a<div style=\"margin-top: 10px; margin-bottom: 40px\"></div><p>b'", () => blocksIn(P, '<p>a<div style="margin-top: 10px; margin-bottom: 40px"></div><p>b'), ['html 0,0 800×108', 'body 8,16 784×76', 'p 8,16 784×18', 'div 8,50 784×0', 'p 8,74 784×18']);
  t.expect("layoutBlock: '<p>a<div style=\"height: 0\"></div><p>b'", () => blocksIn(P, '<p>a<div style="height: 0"></div><p>b'), ['html 0,0 800×84', 'body 8,16 784×52', 'p 8,16 784×18', 'div 8,50 784×0', 'p 8,50 784×18']);
  t.expect("layoutBlock: '<p>a<div style=\"height: 10px\"></div><p>b'", () => blocksIn(P, '<p>a<div style="height: 10px"></div><p>b'), ['html 0,0 800×110', 'body 8,16 784×78', 'p 8,16 784×18', 'div 8,50 784×10', 'p 8,76 784×18']);
  t.expect("layoutBlock: '<p>a<div style=\"border-bottom: 1px solid\"></div><p>b'", () => blocksIn(P, '<p>a<div style="border-bottom: 1px solid"></div><p>b'), ['html 0,0 800×101', 'body 8,16 784×69', 'p 8,16 784×18', 'div 8,50 784×1', 'p 8,67 784×18']);
  t.expect("layoutBlock: '<p>a<div><div></div></div><p>b'", () => blocksIn(P, '<p>a<div><div></div></div><p>b'), ['html 0,0 800×84', 'body 8,16 784×52', 'p 8,16 784×18', 'div 8,50 784×0', 'div 8,50 784×0', 'p 8,50 784×18']);
  t.expect("layoutBlock: '<div><div style=\"margin: 30px 0\"></div><p>a</div>'", () => blocksIn(P, '<div><div style="margin: 30px 0"></div><p>a</div>'), ['html 0,0 800×64', 'body 8,30 784×18', 'div 8,30 784×18', 'div 8,30 784×0', 'p 8,30 784×18']);
  t.expect("layoutBlock: '<p>a</p><div><b></b></div><p>b</p>'", () => blocksIn(P, '<p>a</p><div><b></b></div><p>b</p>'), ['html 0,0 800×84', 'body 8,16 784×52', 'p 8,16 784×18', 'div 8,50 784×0', 'p 8,50 784×18']);
  t.expect("layoutBlock: '<p>a</p><p> <b> </b> </p><p>b</p>'", () => blocksIn(P, '<p>a</p><p> <b> </b> </p><p>b</p>'), ['html 0,0 800×84', 'body 8,16 784×52', 'p 8,16 784×18', 'p 8,50 784×0', 'p 8,50 784×18']);
  t.expect("layoutBlock: '<p>a</p><p><b><br></b></p><p>b</p>'", () => blocksIn(P, '<p>a</p><p><b><br></b></p><p>b</p>'), ['html 0,0 800×118', 'body 8,16 784×86', 'p 8,16 784×18', 'p 8,50 784×18', 'p 8,84 784×18']);
  t.expect("layoutBlock: '<div style=\"padding-bottom: 5px\"><div style=\"margin: 30px 0\"></div></div>'", () => blocksIn(P, '<div style="padding-bottom: 5px"><div style="margin: 30px 0"></div></div>'), ['html 0,0 800×43', 'body 8,30 784×5', 'div 8,30 784×5', 'div 8,30 784×0']);
});

test("As páginas que o WebKit desenhou", (t, P) => {
  checkWebKit(t, P, (pages, n) => `os ${n} blocos das ${pages} páginas batem com o WebKit`, undefined, ["rects"]);
});
