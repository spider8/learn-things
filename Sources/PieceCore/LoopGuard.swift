import Foundation
import LearnCore

/// O prazo das peças do aluno numa página do WebKit. Lá não há `Watchdog`: um laço que não termina
/// prende a página inteira, até o botão que voltaria para a referência. Por isso cada laço do aluno
/// ganha uma conferência do relógio, e o que passa do prazo lança um erro que diz qual peça parou.
/// Uma expressão regular que retrocede sem fim não é um laço do código e fica de fora.
enum LoopGuard {
    /// Quanto uma execução de um laço pode durar. Com as páginas dos laboratórios, um laço certo
    /// leva milissegundos.
    static let seconds = 3.0

    /// O que o código com prazo chama. `messages` tem uma por peça, já no idioma da tela.
    static func prelude(messages: [String]) -> String {
        """
        var __loopLimit = \(Int(seconds * 1000)), __loopMessages = [\(messages.map(PieceRunner.jsString).joined(separator: ","))];
        function __loop(piece) {
          const start = Date.now();
          return () => {
            if (Date.now() - start > __loopLimit) throw Object.assign(new Error(__loopMessages[piece]), { name: 'PieceTimeout' });
            return true;
          };
        }
        function* __each(piece, items) {
          const go = __loop(piece);
          for (const item of items) { go(); yield item; }
        }
        """
    }

    static func message(_ piece: MinePiece, _ language: AppLanguage) -> String {
        let name = piece.title ?? piece.file.name
        return language.t(
            "The piece \(name) spent more than \(Int(seconds)) seconds in one loop and was stopped. Check what ends its loops.",
            "A peça \(name) ficou mais de \(Int(seconds)) segundos num laço e foi interrompida. Confira o que faz os laços dela terminarem.")
    }

    /// Põe o prazo em cada laço de um arquivo já sem tipos. Tudo entra na mesma linha em que o laço
    /// estava, para a linha de um erro continuar a do aluno. O `while` vira um `for`, que tem onde
    /// guardar quando ele começou; no `do`, o `for` de uma volta só fica em volta dele, antes do
    /// rótulo, se houver.
    static let script = """
    self.__guardLoops = (js, piece) => {
      const tokens = __jsTokens(js), type = i => tokens[i]?.type, edits = [];
      const put = (at, text, until = at) => edits.push({ at, until, text });
      const opens = new Set(['parenL', 'braceL', 'bracketL', 'dollarBraceL']);
      const closes = new Set(['parenR', 'braceR', 'bracketR']);
      const closing = i => {
        for (let depth = 0; i < tokens.length; i++) {
          if (opens.has(type(i))) depth++;
          else if (closes.has(type(i)) && --depth === 0) return i;
        }
        return -1;
      };
      // O que pode vir antes de um rótulo; num `case a:` o nome não é rótulo.
      const before = new Set([undefined, 'semi', 'braceL', 'braceR', 'parenR', '_else', '_do']);
      const ends = new Set();
      for (let i = 0; i < tokens.length; i++) {
        const go = '__go' + i;
        if (type(i) === '_do') {
          // Sem chaves não se sabe qual while fecha o do: o arquivo fica como está.
          if (type(i + 1) !== 'braceL') return js;
          const end = closing(i + 1) + 1;
          ends.add(end);
          let first = i;
          while (type(first - 1) === 'colon' && type(first - 2) === 'name' && before.has(type(first - 3))) first -= 2;
          put(tokens[first].start, `for(let ${go}=__loop(${piece}),${go}x=1;${go}x;${go}x=0)`);
          put(tokens[end + 1].end, `${go}()&&(`);
          put(tokens[closing(end + 1)].start, ')');
        } else if (type(i) === '_while' && !ends.has(i)) {
          put(tokens[i].start, 'for', tokens[i].end);
          put(tokens[i + 1].end, `const ${go}=__loop(${piece});${go}()&&(`);
          put(tokens[closing(i + 1)].start, ');');
        } else if (type(i) === '_for') {
          const open = i + 1, close = closing(open);
          const semis = [];
          let of = -1;
          for (let k = open + 1, depth = 0; k < close; k++) {
            if (opens.has(type(k))) depth++;
            else if (closes.has(type(k))) depth--;
            else if (depth === 0 && type(k) === 'semi') semis.push(k);
            else if (depth === 0 && of < 0 && k > open + 1 && js.slice(tokens[k].start, tokens[k].end) === 'of'
                     && !['_const', '_let', '_var'].includes(type(k - 1))) of = k;
          }
          if (semis.length === 2) {
            const [a, b] = semis;
            if (['_const', '_let', '_var'].includes(type(open + 1))) put(tokens[a].start, `,${go}=__loop(${piece})`);
            else {
              put(tokens[open].end, `const ${go}=(`);
              put(tokens[a].start, `${a > open + 1 ? ',' : ''}__loop(${piece}))`);
            }
            put(tokens[a].end, b > a + 1 ? `${go}()&&(` : `${go}()`);
            if (b > a + 1) put(tokens[b].start, ')');
          } else if (of > 0) {
            put(tokens[of].end, ` __each(${piece},(`);
            put(tokens[close].start, '))');
          }
        }
      }
      let out = '', at = 0;
      for (const e of edits.map((e, k) => ({ ...e, k })).sort((a, b) => a.at - b.at || a.k - b.k)) {
        out += js.slice(at, e.at) + e.text;
        at = e.until;
      }
      out += js.slice(at);
      // Na dúvida, a peça roda sem prazo: a que passou nos testes nunca deixa de carregar por causa dele.
      try { new Function('"use strict";' + out); } catch { return js; }
      return out;
    };
    """
}
