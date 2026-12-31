#!/usr/bin/env python3
"""Roda comandos no vim do macOS e grava o que deu, para o motor do app ser comparado com ele.

  python3 -I tools/vim/cases.py                      refaz Tests/LearnCoreTests/VimCases.json, com os casos escritos abaixo
  python3 -I tools/vim/cases.py 5000 7 sorteio.json  5000 casos sorteados com a semente 7; um 4º número limita os comandos por caso
  VIM_CASES=sorteio.json swift test --filter Vim     compara o motor com eles
"""
import json, pathlib, random, re, subprocess, sys, tempfile

AQUI = pathlib.Path(__file__).resolve().parent
TS = "function soma(a, b) {\n  const x = a + b;\n  return x;\n}\n\nsoma(1, (2 + 3));"
C = "int main(void)\n{\n\tint n = 0x45;\n\tif (n & 1) {\n\t\tn >>= 4;\n\t}\n\treturn n;\n}"
MSG = 'let s = "um dois", t = \'tres\';\nlet z = [1, 2, 3];\n\n\nfim\n'
LINHAS = "um\n  dois tres\n\nquatro\n\ncinco\n"
ACENTO = "ação é útil\nnão há mais\nfim"

ESCRITOS = [  # text, cursor (character), keys
    *[(TS, c, k) for c in (0, 9, 25, 40, 60) for k in (
        "w", "3w", "b", "e", "2e", "ge", "W", "B", "E", "0", "^", "$", "2$", "gg", "G", "3G", "j", "2j", "k", "}", "{", "%", "h", "l", "5l", "+", "-", "_",
        "x", "3x", "X", "dw", "d2w", "2dw", "de", "db", "d$", "d0", "D", "dd", "2dd", "dj", "dk", "dG", "dgg", "d}", "d{", "d%", "J", "3J", "~", "4~",
        "cwnovo<Esc>", "c2wnovo<Esc>", "ccnovo<Esc>", "Cnovo<Esc>", "Snovo<Esc>", "snovo<Esc>", "cbnovo<Esc>", "ciwnovo<Esc>", "cawnovo<Esc>",
        "di(", "da(", "ci(z<Esc>", "di{", "da{", "ci{z<Esc>", "dib", "daB", "dip", "dap", "diw", "daw", "diW", "daW",
        "yyp", "yyP", "yy3p", "ywP", "yw2p", "yjp", "ykP", "yiwp", "y$P", "ddp", "xp", "Yp",
        ">>", "2>>", ">j", "<lt><lt>", ">>.", ">ip", "ix<Esc>", "3ix<Esc>", "ax<Esc>", "Ax<Esc>", "Ix<Esc>", "ox<Esc>", "Ox<Esc>", "2ox<Esc>", "o<Esc>", "O<Esc>",
        "rz", "3rz", "r<CR>", "fa", "ta", "2fa", "fa;", "fa;,", "Fa", "Ta", "dfa", "dta", "dFa", "f(;", "ta;", "ta2;",
        "/x<CR>", "/x<CR>n", "/x<CR>N", "?x<CR>", "?x<CR>n", "d/x<CR>", "/soma<CR>n", "*", "#", "2*", "/nada<CR>x",
        "vd", "vey", "veyP", "vlld", "vjd", "Vd", "Vjd", "VjJ", "V>", "Vj>.", "vj>", "viwd", "vi(d", "va(d", "vi{d", "vipd", "v$d", "vo<Esc>", "vjo<Esc>", "ve~", "veU", "viwcz<Esc>",
        "Vcz<Esc>", "Vjy", "Vjyjp", "veyjvep", "yyjVp", "yiwjviwp", "yiwjVp", "yyjviwp", "vwrz", "v<Esc>", "vhd", "vbd",
        "xu", "xxu", "xxuu", "xxuu<C-r>", "xxuu<C-r><C-r>", "ddu", "cwnovo<Esc>u", "ax<Esc>.", "ax<Esc>2.", "dw.", "dw..", "dd.u", "cwz<Esc>w.", "ciwz<Esc>j.", "A;<Esc>j.", "vlld.", "Vd.", "xjp", "ddjp", "dwjP",
        "\"_ddp", "yy\"_ddp", "3dd", "9dd", "d9j", "100x", "9J", "jdd", "Gdd", "GddP", "Gx", "Go<Esc>", "jj$kk", "$jj", "lljjj", "ia b<C-w>c<Esc>", "ia b<C-u>c<Esc>")],
    *[(C, c, k) for c in (0, 17, 24, 45, 52) for k in ("w", "dw", "cwz<Esc>", "j", "jj", "lllj", "di{", "da{", "ci{z<Esc>", "%", "d%", ">>", "<lt><lt>", "o<Esc>", "oz<Esc>", "Oz<Esc>", "J", "S<Esc>", "ccz<Esc>", "vi{y", "dip", "I//<Esc>", "I//<Esc>j.", "ddp", "kddp")],
    *[(MSG, c, k) for c in (0, 12, 22, 30, 50, 55) for k in ("di\"", "da\"", "ci\"z<Esc>", "di'", "da'", "di[", "da[", "ci[z<Esc>", "f,x;x", "f,x;.", "dip", "dap", "}", "}}", "{", "dw", "w", "b", "e", "x", "dd", "J", "cip<Esc>", "yip}p", "o<Esc>", "cw<Esc>", "D", "Cz<Esc>", "gJ", "G", "dG")],
    *[(ACENTO, c, k) for c in (0, 2, 5, 13) for k in ("w", "e", "b", "x", "2x", "dw", "~", "3~", "ré", "ciwú<Esc>", "fé", "dté", "j", "$", "A!<Esc>", "ylp", "v$y", "veU", "xp", "ix<Esc>.", "cwé<Esc>")],
    # The trailing line break closes the last line; it isn't another one.
    *[(LINHAS, c, k) for c in (0, 8, 15, 16, 23, 28) for k in (
        "G", "GG", "9G", ":$<CR>", "Gdd", "dG", "dd", "2dd", "9dd", "yyGp", "yyGP", "yGGp", "}", "2}", "9}", "d}", "}d}", "y}Gp", "{", "Gk", "jjjjj", "Gx", "GD", "GJ", "Go<Esc>", "Gox<Esc>", "Go<Esc>ix<Esc>",
        "GO<Esc>", "GA!<Esc>", "Gcc<Esc>", "Gccx<Esc>", "Gdip", "dap", "Gdap", "GVd", "Vjd", "VGd", "vGd", "vG$d", "ggVGd", "ggdG", "ggdGix<Esc>", "ggdGp", "GVp", "yyGVp", "Gw", "Ge", "Gdw", "G>>", "Gddu", "Gddu<C-r>", "Go<Esc>u",
        "3|", "|", "99|", "d3|", "d99|", "4|j", "99|j", "4|jj", "v4|d", "v99|d", "c4|x<Esc>", "y4|P", "/cinco<CR>n", "*", "G%", "G l", "G ")],
    *[("um\n", 0, k) for k in ("dd", "ddix<Esc>", "ddp", "ddP", "yyp", "x", "j", "G", "}", "d}", "o<Esc>", "ox<Esc>", "J", "Vd", "vd", "cc<Esc>", "ddu")],
    *[("\n", 0, k) for k in ("dd", "ix<Esc>", "ox<Esc>", "yyp", "j", "G", "x", "J", "}")],
    *[(C, c, k) for c in (17, 24, 45) for k in ("|", "3|", "4|", "5|", "7|", "9|", "d6|", "6|j", "v7|d")],
    *[("", 0, k) for k in ("x", "dd", "ia<Esc>", "oa<Esc>", "p", "dw", "w", "b", "J", "G", "ccz<Esc>", "yyp", "D", "u", "vd", "~")],
    # The count that doesn't fit in the text: Vim gives up, and sometimes leaves the cursor along the way.
    *[(t, c, k) for t, cs in ((LINHAS, (0, 8, 15, 16, 24)), ("x\n  \n\ny\n", (0, 2, 5, 6)), ("(a (b) c) d (e (f))\n", (0, 4, 10, 16)), ("\n\num\n\n", (0, 1, 3, 5))) for c in cs for k in (
        "2ge", "d2ge", "3gE", "d3gE", "9b", "d9b", "d2iw", "d3iw", "d2aw", "d3aw", "9aw", "d9aw", "d2aW", "c3awx<Esc>", "y2iwP", "v3awd",
        "d2ip", "d3ip", "d2ap", "d3ap", "c2apx<Esc>", "d2i(", "d2a(", "d3a(", "1%", "34%", "50%", "100%", "101%", "d50%", "c34%x<Esc>", "0chx<Esc>", "0clx<Esc>")],
    *[("a", 0, k) for k in ("x", "dd", "dw", "cwz<Esc>", "yyp", "ylp", "w", "e", "b", "xu", "J", "diw", "daw")],
]

PASSOS = (["w", "b", "e", "W", "B", "E", "0", "^", "$", "j", "k", "h", "l", "gg", "G", "ge", "}", "{", "%", "5|", "fa", "t ", "F(", "Tn", ";", ",", "+", "-", "2w", "3l", "2j", "4e"],
          ["x", "X", "dd", "dw", "de", "db", "dW", "d$", "d0", "dj", "dk", "d}", "d{", "df ", "dtn", "d%", "dge", "D", "J", "~", "yy", "yw", "Y", "y$", "yj", "yk", "yiw", "p", "P", "2p", ">>", "<lt><lt>", ">j", "rz", "2x", "3dd", "d2w",
           "diw", "daw", "dip", "dap", "di(", "da(", "di{", "da{", "di\"", "da\"", "d/n<CR>", "d2j", "2J", "dG", "dgg", "dB", "d4|", "dE", "dh", "dl", "d2h", "u", "<C-r>", "."],
          ["iab<Esc>", "a(<Esc>", "A;<Esc>", "I_<Esc>", "ox<Esc>", "Oy<Esc>", "o<Esc>", "cwq<Esc>", "ceq<Esc>", "cbq<Esc>", "ccq<Esc>", "Cq<Esc>", "sq<Esc>", "S<Esc>", "ciwq<Esc>", "cawq<Esc>", "ci(q<Esc>", "c2wq<Esc>", "cjq<Esc>", "2iab<Esc>", "c$q<Esc>", "cipq<Esc>"],
          ["vd", "vjd", "Vd", "Vjd", "vey", "vwd", "viwd", "vawd", "Vkd", "vby", "v$d", "Vy", "V>", "Vjd", "VjJ", "vecq<Esc>", "ve~", "vp", "Vp", "viwp", "vipd", "v}d", "vi(d", "vhd", "vllrq", "vjy", "Vcq<Esc>", "vlU"])


def sortear(n, semente, passos):
    r = random.Random(semente)
    textos = [TS, C, MSG, ACENTO, "a b  c\n\n  d e\n", LINHAS, "x\n\n\ny", "  foo(bar, baz(1))\n    end", "um\ndois\ntres\nquatro"]
    for _ in range(n):
        t = r.choice(textos)
        yield t, r.randrange(len(t)), "".join(r.choice(r.choices(PASSOS, (5, 6, 3, 2))[0]) for _ in range(r.randint(1, passos)))


CRU = {"<Esc>": "\x1b", "<CR>": "\r", "<lt>": "<"}
def cru(k):
    k = re.sub(r"<C-(.)>", lambda m: chr(ord(m[1]) & 31), k)
    return re.sub("<Esc>|<CR>|<lt>", lambda m: CRU[m[0]], k)


ROTEIRO = r"""
set nocompatible encoding=utf-8 autoindent shiftwidth=2 tabstop=4 expandtab nosmartindent startofline nojoinspaces wrapscan backspace=2 nrformats= noswapfile viminfo= belloff=all isfname=@ matchpairs=(:),{:},[:] lines=60
let casos = json_decode(join(readfile('ENTRA'), ''))
let saida = []
for c in casos
  silent! enew!
  let velho = &ul
  set ul=-1
  call setline(1, c.linhas)
  let &ul = velho
  let &expandtab = c.espacos
  let &shiftwidth = c.espacos ? 2 : 4
  call setreg('"', '', 'c')
  let @/ = ''
  call setcharsearch({'char': ''})
  silent! call feedkeys("A\<Esc>", 'tx')
  call cursor(c.l, c.c)
  silent! call feedkeys(c.teclas, 'tx')
  call add(saida, {'linhas': getline(1, '$'), 'l': line('.'), 'c': col('.')})
endfor
call writefile([json_encode(saida)], 'SAI')
qa!
"""


def u16(s):
    return len(s.encode("utf-16-le")) // 2


def rodar(casos):
    with tempfile.TemporaryDirectory() as d:
        d = pathlib.Path(d)
        entra = []
        for t, i, k in casos:
            antes = t[:i].split("\n")
            linhas = t.removesuffix("\n").split("\n")
            l = min(i - sum(len(x) + 1 for x in antes[:-1]), max(0, len(linhas[len(antes) - 1]) - 1))
            entra.append({"linhas": linhas, "l": len(antes), "c": len(antes[-1][:l].encode()) + 1, "teclas": cru(k), "espacos": "\t" not in t})
        (d / "e.json").write_text(json.dumps(entra, ensure_ascii=False))
        (d / "r.vim").write_text(ROTEIRO.replace("ENTRA", str(d / "e.json")).replace("SAI", str(d / "s.json")))
        subprocess.run(["/usr/bin/vim", "-u", "NONE", "-i", "NONE", "-n", "-N", "-es", "-S", str(d / "r.vim")], timeout=600, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        sai = json.loads((d / "s.json").read_text())
    for (t, _, k), e, s in zip(casos, entra, sai):
        def onde(linhas, l, c):
            return sum(u16(x) + 1 for x in linhas[:l - 1]) + u16(linhas[l - 1].encode()[:c - 1].decode())
        yield {"text": t, "cursor": onde(e["linhas"], e["l"], e["c"]), "keys": k, "result": "\n".join(s["linhas"]) + ("\n" if t.endswith("\n") else ""), "position": onde(s["linhas"], s["l"], s["c"])}


if __name__ == "__main__":
    if len(sys.argv) > 1:
        casos, destino = list(sortear(int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[4]) if len(sys.argv) > 4 else 6)), pathlib.Path(sys.argv[3])
    else:
        casos, destino = ESCRITOS, AQUI.parent.parent / "Tests" / "LearnCoreTests" / "VimCases.json"
    feitos = list(rodar(casos))
    destino.write_text("[\n" + ",\n".join(json.dumps(c, ensure_ascii=False) for c in feitos) + "\n]\n")
    print(len(feitos), "casos em", destino)
