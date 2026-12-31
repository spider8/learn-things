import Foundation
import Testing
@testable import TCPCore
import PieceCore
import LearnCore

private let sources = try! StackSources.load(from: StackSources.resourceDirectory)
private let runner = NetworkRunner(sources: sources)
private let books = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map { language in
    (language, Part.allCases.map { try! CheckpointBook.load(from: StackSources.resourceDirectory, sources: sources, part: $0, language: language) })
})

private func checkpoint(_ id: String, _ language: AppLanguage) -> Checkpoint? {
    books[language]?.lazy.compactMap { $0.checkpoint(id: id) }.first
}

/// A wrong but plausible answer: the reference solution with one snippet replaced.
struct WrongAnswer: CustomTestStringConvertible, Sendable {
    let checkpoint: String
    let mistake: String
    let find: String
    let replace: String

    var testDescription: String { "\(checkpoint): \(mistake)" }

    init(_ checkpoint: String, _ mistake: String, _ find: String, _ replace: String) {
        self.checkpoint = checkpoint
        self.mistake = mistake
        self.find = find
        self.replace = replace
    }
}

private let wrongAnswers: [WrongAnswer] = [
    .init("bytestream", "escreve depois de fechar", "if (this.closed) return;", ""),
    .init("bytestream", "ignora a capacidade", "data.slice(0, this.availableCapacity())", "data"),
    .init("bytestream", "terminado sem esvaziar", "return this.closed && this.buffer.length === 0;", "return this.closed;"),
    .init("bytestream", "erro também fecha", "setError(): void { this.error = true; }", "setError(): void { this.error = true; this.closed = true; }"),
    .init("bytestream", "pop conta o pedido, não o lido", "this.popped += n;", "this.popped += len;"),
    .init("bytestream", "o erro também impede novas escritas", "if (this.closed) return;", "if (this.closed || this.error) return;"),
    .init("bytestream", "com erro, a fila já conta como terminada",
          "return this.closed && this.buffer.length === 0;",
          "return (this.closed && this.buffer.length === 0) || this.error;"),

    .init("reassembler", "guarda além da capacidade", "Math.min(firstIndex + data.length, limit)", "firstIndex + data.length"),
    .init("reassembler", "fecha assim que o último chega", "if (this.endIndex !== null && this.output.bytesPushed() === this.endIndex)", "if (isLastSubstring)"),
    .init("reassembler", "guarda de novo o que já foi escrito", "Math.max(firstIndex, next)", "firstIndex"),
    .init("reassembler", "só anota o fim se o último pedaço cabe",
          "if (isLastSubstring) this.endIndex",
          "if (isLastSubstring && firstIndex + data.length <= this.output.bytesPushed() + this.output.availableCapacity()) this.endIndex"),

    .init("receiver", "unwrap sempre com checkpoint 0", "unwrap(msg.seqno, this.isn, this.stream.bytesPushed() + 1)", "unwrap(msg.seqno, this.isn, 0)"),
    .init("receiver", "o ack não conta o FIN", " + (this.stream.isClosed() ? 1 : 0)", ""),
    .init("receiver", "janela sem o teto de 65.535", "Math.min(this.stream.availableCapacity(), 65535)", "this.stream.availableCapacity()"),
    .init("receiver", "aceita dados antes do SYN", "if (!msg.SYN) return;", ""),
    .init("receiver", "wrap sem dar a volta", "return (zeroPoint + (n % TWO_32)) % TWO_32;", "return zeroPoint + n;"),
    .init("receiver", "ack sem contar o SYN", "wrap(this.stream.bytesPushed() + 1 + ", "wrap(this.stream.bytesPushed() + "),
    .init("receiver", "todo SYN troca o ISN", "if (this.isn === null) {\n      if (!msg.SYN) return;\n      this.isn = msg.seqno;\n    }", "if (msg.SYN) this.isn = msg.seqno;\n    if (this.isn === null) return;"),
    .init("receiver", "unwrap com o resto negativo do JavaScript", "(w - zeroPoint + TWO_32) % TWO_32", "(w - zeroPoint) % TWO_32"),
    .init("receiver", "o RST só sabe do erro que ele mesmo recebeu",
          "\n  constructor(private readonly reassembler: Reassembler, private readonly stream: ByteStream) {}\n\n  receive(msg: TCPSenderMessage): void {\n    if (msg.RST) {\n      this.stream.setError();\n      return;\n    }\n    if (this.isn === null) {\n      if (!msg.SYN) return;\n      this.isn = msg.seqno;\n    }\n    const absolute = unwrap(msg.seqno, this.isn, this.stream.bytesPushed() + 1);\n    if (absolute === 0 && !msg.SYN) return;\n    const streamIndex = absolute + (msg.SYN ? 1 : 0) - 1;\n    this.reassembler.insert(streamIndex, msg.payload, msg.FIN);\n  }\n\n  send(): TCPReceiverMessage {\n    const ackno = this.isn === null\n      ? null\n      : wrap(this.stream.bytesPushed() + 1 + (this.stream.isClosed() ? 1 : 0), this.isn);\n    return {\n      ackno,\n      windowSize: Math.min(this.stream.availableCapacity(), 65535),\n      RST: this.stream.hasError(),",
          "  private rst = false;\n\n  constructor(private readonly reassembler: Reassembler, private readonly stream: ByteStream) {}\n\n  receive(msg: TCPSenderMessage): void {\n    if (msg.RST) {\n      this.rst = true;\n      this.stream.setError();\n      return;\n    }\n    if (this.isn === null) {\n      if (!msg.SYN) return;\n      this.isn = msg.seqno;\n    }\n    const absolute = unwrap(msg.seqno, this.isn, this.stream.bytesPushed() + 1);\n    if (absolute === 0 && !msg.SYN) return;\n    const streamIndex = absolute + (msg.SYN ? 1 : 0) - 1;\n    this.reassembler.insert(streamIndex, msg.payload, msg.FIN);\n  }\n\n  send(): TCPReceiverMessage {\n    const ackno = this.isn === null\n      ? null\n      : wrap(this.stream.bytesPushed() + 1 + (this.stream.isClosed() ? 1 : 0), this.isn);\n    return {\n      ackno,\n      windowSize: Math.min(this.stream.availableCapacity(), 65535),\n      RST: this.rst,"),

    .init("sender", "janela zero trava o emissor", "this.acked + Math.max(this.window, 1)", "this.acked + this.window"),
    .init("sender", "dobra o RTO na sondagem de janela zero", "if (this.window > 0) {", "{"),
    .init("sender", "aceita ack do que nunca enviou", "if (ack !== null && ack > this.next) return;", ""),
    .init("sender", "retransmite tudo o que está pendente", "transmit(this.outstanding[0]);", "for (const m of this.outstanding) transmit(m);"),
    .init("sender", "ack parcial reinicia o temporizador", "if (!newData) return;", ""),
    .init("sender", "FIN sem espaço na janela", "this.input.isFinished() && room > msg.payload.length", "this.input.isFinished()"),
    .init("sender", "FIN quando o input fechou, e não quando terminou", "this.input.isFinished() && room", "this.input.isClosed() && room"),
    .init("sender", "segmento maior que o máximo", "Math.min(MAX_PAYLOAD_SIZE, room)", "room"),
    .init("sender", "o RTO nunca volta ao inicial", "this.rto = this.initialRTO;", ""),
    .init("sender", "janela que encolhe vira espaço negativo", "while (this.next < rightEdge && !this.finSent) {", "while (this.next !== rightEdge && !this.finSent) {"),
    .init("sender", "o temporizador já corre antes do primeiro envio", "private timerRunning = false;", "private timerRunning = true;"),
    .init("sender", "um ack mais antigo não atualiza a janela",
          "    this.window = msg.windowSize;\n    if (ack === null || ack <= this.acked) return;",
          "    if (ack !== null && ack < this.acked) return;\n    this.window = msg.windowSize;\n    if (ack === null || ack <= this.acked) return;"),
    .init("sender", "a retransmissão ganha o RST de agora", "transmit(this.outstanding[0]);", "transmit({ ...this.outstanding[0], RST: this.input.hasError() });"),
    .init("sender", "um tick longo retransmite várias vezes",
          "    if (this.elapsed < this.rto || !this.outstanding.length) return;\n    transmit(this.outstanding[0]);\n    if (this.window > 0) {\n      this.retransmissions++;\n      this.rto *= 2;\n    }\n    this.elapsed = 0;",
          "    let left = this.elapsed;\n    while (left >= this.rto && this.outstanding.length) {\n      left -= this.rto;\n      transmit(this.outstanding[0]);\n      if (this.window > 0) { this.retransmissions++; this.rto *= 2; }\n      this.elapsed = 0;\n    }"),
    .init("sender", "lê o ack que vem com um RST",
          "      this.input.setError();\n      return;",
          "      this.input.setError();\n      if (msg.ackno !== null) this.acked = Math.max(this.acked, unwrap(msg.ackno, this.isn, this.next));\n      return;"),

    .init("interface", "repete o pedido ARP a cada datagrama", "if (this.requested.has(nextHop)) return;", ""),
    .init("interface", "aceita quadro de outro destino", "if (frame.dst !== this.mac && frame.dst !== BROADCAST) return;", ""),
    .init("interface", "responde ARP que não é para ela", "arp.op === 'request' && arp.targetIp === this.ip", "arp.op === 'request'"),
    .init("interface", "a tabela ARP nunca expira", "if (entry.age >= ARP_ENTRY_TTL) this.arpCache.delete(ip);", ""),
    .init("interface", "só aprende com respostas",
          "this.arpCache.set(arp.senderIp, { mac: arp.senderMac, age: 0 });",
          "if (arp.op === 'reply') this.arpCache.set(arp.senderIp, { mac: arp.senderMac, age: 0 });"),
    .init("interface", "só aprende se perguntou ou se é com ela",
          "this.arpCache.set(arp.senderIp, { mac: arp.senderMac, age: 0 });",
          "if (this.requested.has(arp.senderIp) || arp.targetIp === this.ip) this.arpCache.set(arp.senderIp, { mac: arp.senderMac, age: 0 });"),
    .init("interface", "guarda para sempre o que ninguém respondeu", "this.waiting.delete(ip);", ""),
    .init("interface", "um pedido vencido derruba os outros", "this.requested.delete(ip);\n      this.waiting.delete(ip);", "this.requested.clear();\n      this.waiting.clear();"),
    .init("interface", "a fila de espera nunca esvazia", "this.waiting.delete(arp.senderIp);", ""),
    .init("interface", "só a primeira entrada do cache envelhece", "if (entry.age >= ARP_ENTRY_TTL) this.arpCache.delete(ip);", "if (entry.age >= ARP_ENTRY_TTL) this.arpCache.delete(ip);\n      break;"),
    .init("interface", "um pedido vencido por tick", "this.requested.delete(ip);\n      this.waiting.delete(ip);", "this.requested.delete(ip);\n      this.waiting.delete(ip);\n      break;"),
    .init("interface", "aprende o MAC do quadro, e não o da mensagem",
          "    this.arpCache.set(arp.senderIp, { mac: arp.senderMac, age: 0 });",
          "    this.arpCache.set(arp.senderIp, { mac: frame.src, age: 0 });"),
    .init("interface", "joga fora o datagrama que vem em broadcast",
          "    if (frame.type === 'ipv4') {",
          "    if (frame.type === 'ipv4') {\n      if (frame.dst === BROADCAST) return;"),
    .init("interface", "só guarda datagrama para o próprio IP",
          "      this.received.push(frame.payload as IPv4Datagram);",
          "      if ((frame.payload as IPv4Datagram).dst === this.ip) this.received.push(frame.payload as IPv4Datagram);"),

    .init("router", "a primeira rota que casa", "hit && (!best || r.length > best.length)", "hit && !best"),
    .init("router", "não desconta o TTL", "dgram.ttl -= 1;", ""),
    .init("router", "encaminha com TTL 1", "dgram.ttl <= 1", "dgram.ttl <= 0"),
    .init("router", "a rota padrão /0 não casa", "r.length === 0 || ", ""),
    .init("router", "ignora o próximo salto", "best.nextHop ?? dgram.dst", "dgram.dst"),
    .init("router", "compara o destino com o prefixo sem máscara", "(dst ^ r.prefix) >>> (32 - r.length) === 0", "dst - (dst % 2 ** (32 - r.length)) === r.prefix"),
    .init("router", "não devolve pela interface de entrada",
          "if (!best || dgram.ttl <= 1) continue;",
          "if (!best || dgram.ttl <= 1 || this.interfaces[best.interfaceNum] === iface) continue;"),

    .init("requestline", "aceita método minúsculo", "if (!/^[A-Z]+$/.test(method))", "if (method === '')"),
    .init("requestline", "aceita método vazio", "/^[A-Z]+$/", "/^[A-Z]*$/"),
    .init("requestline", "aceita HTTP/1.0", "if (version !== 'HTTP/1.1')", "if (!version.startsWith('HTTP/'))"),
    .init("requestline", "não consome o CRLF", "consumed: end + 2 }", "consumed: end }"),
    .init("requestline", "guarda a versão com o prefixo", "version: '1.1' }", "version }"),
    .init("requestline", "aceita partes demais", "if (parts.length !== 3)", "if (parts.length < 3)"),
    .init("requestline", "aceita alvo vazio", "if (target === '') throw new Error('empty request target');", ""),
    .init("requestline", "separa em qualquer espaço, até tabulação", ".split(' ');", ".split(/\\s/);"),
    .init("requestline", "só aceita uma lista fixa de métodos",
          "!/^[A-Z]+$/.test(method)",
          "!['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'HEAD', 'OPTIONS'].includes(method)"),
    .init("requestline", "o alvo tem de começar com barra", "if (target === '')", "if (target[0] !== '/' && target !== '*')"),
    .init("requestline", "recusa a linha antes do CRLF",
          "  if (end === -1) return { line: null, consumed: 0 };",
          "  if (end === -1) {\n    if (data && !/^[A-Z]/.test(data)) throw new Error('method');\n    return { line: null, consumed: 0 };\n  }"),
    .init("requestline", "tira os espaços das pontas da linha", "data.slice(0, end).split(' ')", "data.slice(0, end).trim().split(' ')"),
    .init("requestline", "um LF sozinho termina a linha", "const end = data.indexOf(CRLF);", "const end = data.indexOf('\\n') < 0 ? -1 : data.indexOf('\\n') - 1;"),

    .init("headers", "aceita espaço antes dos dois-pontos", "if (!TOKEN.test(name))", "if (name.trim() === '')"),
    .init("headers", "replace manda o campo para o fim", "this.fields.set(name.toLowerCase(), value);\n  }\n\n  delete", "this.fields.delete(name.toLowerCase());\n    this.fields.set(name.toLowerCase(), value);\n  }\n\n  delete"),
    .init("headers", "get diferencia maiúsculas", "return this.fields.get(name.toLowerCase());", "return this.fields.get(name);"),
    .init("headers", "campo repetido substitui o anterior", "old === undefined ? value : old + ', ' + value", "value"),
    .init("headers", "linha vazia não consome o CRLF", "return { n: 2, done: true };", "return { n: 0, done: true };"),
    .init("headers", "valor sem tirar os espaços", "this.set(name, line.slice(colon + 1).trim());", "this.set(name, line.slice(colon + 1));"),
    .init("headers", "nome só com letras, dígitos e hífen", "/^[A-Za-z0-9!#$%&'*+\\-.^_`|~]+$/", "/^[A-Za-z0-9-]+$/"),
    .init("headers", "nome aceita quase qualquer caractere", "/^[A-Za-z0-9!#$%&'*+\\-.^_`|~]+$/", "/^[^\\s:@]+$/"),
    .init("headers", "o hífen da lista vira intervalo e deixa passar a vírgula", "+\\-.^", "+-.^"),
    .init("headers", "conta com o espaço depois dos dois-pontos", "line.slice(colon + 1)", "line.slice(colon + 2)"),
    .init("headers", "um valor vazio conta como campo ausente", "old === undefined ? value", "!old ? value"),
    .init("headers", "uma linha só de espaços encerra a seção",
          "if (end === 0) return { n: 2, done: true };",
          "if (data.slice(0, end).trim() === '') return { n: end + 2, done: true };"),
    .init("headers", "um LF sozinho termina a linha", "const end = data.indexOf(CRLF);", "const end = data.indexOf('\\n') < 0 ? -1 : data.indexOf('\\n') - 1;"),

    .init("request", "ignora o Content-Length", "if (done) this.state = this.contentLength() > 0 ? 'body' : 'done';", "if (done) this.state = 'done';"),
    .init("request", "o corpo engole o buffer inteiro", "const take = this.buffer.slice(0, missing);", "const take = this.buffer;"),
    .init("request", "aceita corpo maior que o anunciado", "if (this.state === 'done' && this.buffer.length > 0) throw new Error('body longer than Content-Length');", ""),
    .init("request", "um passo por push", "while (this.state !== 'done') {", "for (let i = 0; i < 1 && this.state !== 'done'; i++) {"),
    .init("request", "Content-Length com parseInt", "if (!/^\\d+$/.test(value)) throw", "if (Number.isNaN(parseInt(value))) throw"),
    .init("request", "Content-Length com sinal", "if (!/^\\d+$/.test(value)) throw", "if (!Number.isInteger(Number(value))) throw"),
    .init("request", "o body só aparece quando chega inteiro", "const take = this.buffer.slice(0, missing);", "if (this.buffer.length < missing) return 0;\n        const take = this.buffer.slice(0, missing);"),
    .init("request", "Content-Length só confere o começo", "/^\\d+$/", "/^\\d+/"),
    .init("request", "o que falta do corpo ignora o que já chegou", "this.contentLength() - this.req.body.length", "this.contentLength()"),
    .init("request", "Content-Length com Number, sem o sinal",
          "if (!/^\\d+$/.test(value))",
          "if (!Number.isInteger(Number(value)) || Number(value) < 0 || value[0] === '+')"),
    .init("request", "Content-Length vazio vale zero", "if (value === undefined) return 0;", "if (!value) return 0;"),
    .init("request", "sem Content-Length, o corpo é o resto",
          "if (done) this.state = this.contentLength() > 0 ? 'body' : 'done';\n        return n;",
          "if (done) {\n          this.state = this.contentLength() > 0 ? 'body' : 'done';\n          if (this.req.headers.get('content-length') === undefined) { this.req.body = this.buffer.slice(n); return this.buffer.length; }\n        }\n        return n;"),
    .init("request", "a sobra só é erro quando há Content-Length",
          "if (this.state === 'done' && this.buffer.length > 0) throw",
          "if (this.state === 'done' && this.buffer.length > 0 && this.contentLength() > 0) throw"),
    .init("request", "um GET nunca tem corpo", "this.contentLength() > 0 ? 'body' : 'done'", "this.contentLength() > 0 && this.req.method !== 'GET' ? 'body' : 'done'"),

    .init("response", "frase de status sempre OK", "(REASONS[code] ?? '')", "'OK'"),
    .init("response", "cabeçalhos sem a linha vazia", "this.out.push(text + CRLF);", "this.out.push(text);"),
    .init("response", "corpo antes dos cabeçalhos", "this.expect('body');", ""),
    .init("response", "linha de status com LF", "(REASONS[code] ?? '') + CRLF", "(REASONS[code] ?? '') + '\\n'"),
    .init("response", "padrão sem Connection: close", "h.set('Connection', 'close');", ""),
    .init("response", "aceita o status depois do corpo", "    this.expect('status');", "    if (this.state === 'headers') throw new Error('status twice');"),
    .init("response", "o mesmo Headers em toda chamada",
          "function defaultHeaders(contentLength: number): Headers {\n  const h = new Headers();\n  h.set('Content-Length', String(contentLength));\n  h.set('Connection', 'close');\n  h.set('Content-Type', 'text/plain');\n  return h;",
          "const SHARED = new Headers();\nfunction defaultHeaders(contentLength: number): Headers {\n  const h = SHARED;\n  h.replace('Content-Length', String(contentLength));\n  h.replace('Connection', 'close');\n  h.replace('Content-Type', 'text/plain');\n  return h;"),
    .init("response", "aceita o corpo antes do status", "    this.expect('body');", "    if (this.state === 'headers') throw new Error('headers first');"),

    .init("chunked", "tamanho em decimal", "data.length.toString(16)", "String(data.length)"),
    .init("chunked", "manda o pedaço vazio", "if (data.length === 0) return;", ""),
    .init("chunked", "fim sem o CRLF final", "this.writer.writeBody(text + CRLF);", "this.writer.writeBody(text);"),
    .init("chunked", "esquece os trailers", "for (const [name, value] of trailers?.entries() ?? []) text += name + ': ' + value + CRLF;", ""),
    .init("chunked", "trailers sem campos ficam sem a linha vazia",
          "this.writer.writeBody(text + CRLF);",
          "this.writer.writeBody(trailers && !trailers.entries().length ? text : text + CRLF);"),
    .init("chunked", "trailers sem campos ganham uma linha vazia a mais",
          "    for (const [name, value] of trailers?.entries() ?? []) text += name + ': ' + value + CRLF;",
          "    if (trailers) text += trailers.entries().map(([name, value]) => name + ': ' + value).join(CRLF) + CRLF;"),

    .init("server", "pedido malformado sem 400", "} catch {\n      return this.fail(400, 'Bad Request');", "} catch {\n      return this.close();"),
    .init("server", "handler quebrado sem 500", "if (!wrote) return this.fail(500, 'Internal Server Error');", ""),
    .init("server", "pedido cortado fecha calado", "if (this.received > 0) return this.fail(400, 'Bad Request');", ""),
    .init("server", "continua depois de responder", "if (this.finished || data.length === 0) return;", "if (data.length === 0) return;"),
    .init("server", "responde antes do pedido completo", "if (!this.parser.done()) return;", ""),
    .init("server", "end sem dados não marca como fechado", "if (this.received > 0) return this.fail(400, 'Bad Request');\n    this.close();", "if (this.received > 0) return this.fail(400, 'Bad Request');\n    this.out.close();"),
    .init("server", "um byte só não conta como pedido", "if (this.received > 0) return", "if (this.received > 1) return"),
    .init("server", "responde mesmo com bytes a mais depois do pedido",
          "    } catch {\n      return this.fail(400, 'Bad Request');",
          "    } catch {\n      if (!this.parser.done()) return this.fail(400, 'Bad Request');"),
    .init("server", "um pedaço vazio conta como pedido começado", "|| data.length === 0) return;\n    this.received += data.length;", ") return;\n    this.received++;"),
    .init("server", "conta como escrita a chamada que o writer recusou",
          "    const w = new ResponseWriter({\n      push: bytes => {\n        wrote = true;\n        this.out.push(bytes);\n      },\n      close: () => this.out.close(),\n    });",
          "    class Tracked extends ResponseWriter {\n      writeStatusLine(c: number) { wrote = true; super.writeStatusLine(c); }\n      writeHeaders(h: Headers) { wrote = true; super.writeHeaders(h); }\n      writeBody(d: string) { wrote = true; super.writeBody(d); }\n    }\n    const w = new Tracked(this.out);"),
    .init("server", "responde 500 por um handler que não escreveu nada",
          "      if (!wrote) return this.fail(500, 'Internal Server Error');\n    }\n",
          "    }\n    if (!wrote) return this.fail(500, 'Internal Server Error');\n"),

    .init("persistent", "joga fora a sobra", "this.buffer = this.buffer.slice(next.consumed);", "this.buffer = '';"),
    .init("persistent", "um pedido por receive", "while (!this.finished) {", "for (let i = 0; i < 1 && !this.finished; i++) {"),
    .init("persistent", "o corpo vira o próximo pedido", "consumed: end }", "consumed: at }"),
    .init("persistent", "ignora Connection: close", "if (options.some(option => option.trim() === 'close')) this.close();", ""),
    .init("persistent", "close só quando é o valor inteiro", "options.some(option => option.trim() === 'close')", "request.headers.get('connection') === 'close'"),
    .init("persistent", "aceita pedido sem Host", "if (headers.get('host') === undefined) throw new Error('missing Host');", ""),
    .init("persistent", "só recusa Transfer-Encoding junto com Content-Length", "if (headers.get('transfer-encoding') !== undefined)", "if (headers.get('transfer-encoding') !== undefined && headers.get('content-length') !== undefined)"),
    .init("persistent", "espera o corpo para recusar", "if (headers.get('transfer-encoding') !== undefined) throw new Error('Transfer-Encoding is not supported');\n    const length",
          "if (headers.get('transfer-encoding') !== undefined && this.buffer.length >= at + Number(headers.get('content-length') ?? '0')) throw new Error('Transfer-Encoding is not supported');\n    const length"),
    .init("persistent", "fecha calado no meio de um pedido", "if (this.buffer.length > 0) return this.fail(400, 'Bad Request');", ""),
    .init("persistent", "continua depois de meia resposta", "return wrote ? this.close() : this.fail(500, 'Internal Server Error');", "return wrote ? undefined : this.fail(500, 'Internal Server Error');"),
    .init("persistent", "não confere o Content-Length", "if (!/^\\d+$/.test(length)) throw", "if (false) throw"),
    .init("persistent", "um byte só não conta como pedido", "if (this.buffer.length > 0) return", "if (this.buffer.length > 1) return"),
    .init("persistent", "procura close em qualquer lugar do valor", "option.trim() === 'close'", "option.includes('close')"),
    .init("persistent", "separa a lista só por vírgula e espaço", ".split(',')", ".split(', ')"),
    .init("persistent", "só recusa Transfer-Encoding quando é chunked",
          "headers.get('transfer-encoding') !== undefined",
          "headers.get('transfer-encoding') === 'chunked'"),
    .init("persistent", "aceita um Transfer-Encoding vazio", "headers.get('transfer-encoding') !== undefined", "headers.get('transfer-encoding')"),
    .init("persistent", "Content-Length vazio vale zero", "headers.get('content-length') ?? '0'", "headers.get('content-length') || '0'"),
    .init("persistent", "aceita dois Content-Length diferentes",
          "    if (!/^\\d+$/.test(length)) throw new Error('invalid Content-Length: ' + JSON.stringify(length));\n\n    const end = at + Number(length);",
          "    if (!/^\\d+(, \\d+)*$/.test(length)) throw new Error('invalid Content-Length: ' + JSON.stringify(length));\n\n    const end = at + parseInt(length, 10);"),
    .init("persistent", "Content-Length com Number, sem o sinal",
          "!/^\\d+$/.test(length)",
          "!Number.isInteger(Number(length)) || Number(length) < 0 || length[0] === '+'"),
    .init("persistent", "responde 500 por um handler que não escreveu nada",
          "    const options =",
          "    if (!wrote) return this.fail(500, 'Internal Server Error');\n    const options ="),
    .init("persistent", "espera o corpo para sentir falta do Host",
          "    if (headers.get('host') === undefined) throw new Error('missing Host');\n    if (headers.get('transfer-encoding') !== undefined) throw new Error('Transfer-Encoding is not supported');\n    const length = headers.get('content-length') ?? '0';\n    if (!/^\\d+$/.test(length)) throw new Error('invalid Content-Length: ' + JSON.stringify(length));\n\n    const end = at + Number(length);\n    if (this.buffer.length < end) return null;",
          "    if (headers.get('transfer-encoding') !== undefined) throw new Error('Transfer-Encoding is not supported');\n    const length = headers.get('content-length') ?? '0';\n    if (!/^\\d+$/.test(length)) throw new Error('invalid Content-Length: ' + JSON.stringify(length));\n\n    const end = at + Number(length);\n    if (this.buffer.length < end) return null;\n    if (headers.get('host') === undefined) throw new Error('missing Host');"),
    .init("persistent", "conta como escrita a chamada que o writer recusou",
          "    const w = new ResponseWriter({\n      push: bytes => {\n        wrote = true;\n        this.out.push(bytes);\n      },\n      close: () => this.out.close(),\n    });",
          "    class Tracked extends ResponseWriter {\n      writeStatusLine(c: number) { wrote = true; super.writeStatusLine(c); }\n      writeHeaders(h: Headers) { wrote = true; super.writeHeaders(h); }\n      writeBody(d: string) { wrote = true; super.writeBody(d); }\n    }\n    const w = new Tracked(this.out);"),

    .init("checksum", "um vai-um só", "while (sum > 0xffff) sum = (sum & 0xffff) + (sum >>> 16);", "sum = ((sum & 0xffff) + (sum >>> 16)) & 0xffff;"),
    .init("checksum", "joga fora o vai-um", "while (sum > 0xffff) sum = (sum & 0xffff) + (sum >>> 16);", "sum &= 0xffff;"),
    .init("checksum", "bytes trocados na palavra", "bytes[i] * 256 + (bytes[i + 1] ?? 0)", "bytes[i] + (bytes[i + 1] ?? 0) * 256"),
    .init("checksum", "o byte que sobra vai para baixo", "bytes[i] * 256 + (bytes[i + 1] ?? 0)", "(i + 1 < bytes.length ? bytes[i] * 256 + bytes[i + 1] : bytes[i])"),
    .init("checksum", "não vira os bits", "return 0xffff - onesComplementSum(bytes);", "return onesComplementSum(bytes);"),
    .init("checksum", "sem os endereços no pseudocabeçalho", "...address(src), ...address(dst), 0, 6", "0, 6"),
    .init("checksum", "tamanho em um byte só", "[segment.length >>> 8, segment.length & 0xff]", "[0, segment.length & 0xff]"),
    .init("checksum", "completa o segmento de quem chamou",
          "  const length = [segment.length >>> 8, segment.length & 0xff];",
          "  const length = [segment.length >>> 8, segment.length & 0xff];\n  if (segment.length % 2) segment.push(0);"),
    .init("checksum", "completa com zero a lista recebida", "  let sum = 0;", "  if (bytes.length % 2) bytes.push(0);\n  let sum = 0;"),

    .init("rtt", "a média antes da variação",
          "this.variation = (3 / 4) * this.variation + (1 / 4) * Math.abs(this.smoothed - rtt);", "this.smoothed = (7 / 8) * this.smoothed + (1 / 8) * rtt;\n      this.variation = (3 / 4) * this.variation + (1 / 4) * Math.abs(this.smoothed - rtt);\n      this.smoothed = (this.smoothed - (1 / 8) * rtt) / (7 / 8);"),
    .init("rtt", "diferença sem módulo", "Math.abs(this.smoothed - rtt)", "(rtt - this.smoothed)"),
    .init("rtt", "mede a retransmissão", "if (retransmitted) return;", ""),
    .init("rtt", "a retransmissão desfaz a dobra", "if (retransmitted) return;", "if (retransmitted) {\n      if (this.smoothed !== null) this.current = this.clamp(this.smoothed + 4 * this.variation);\n      return;\n    }"),
    .init("rtt", "o mínimo entra na média", "this.smoothed = rtt;", "this.smoothed = Math.max(rtt, this.minRTO);"),
    .init("rtt", "a dobra não tem teto", "Math.min(this.current * 2, this.maxRTO)", "this.current * 2"),
    .init("rtt", "a primeira medida sem variação", "this.variation = rtt / 2;", "this.variation = 0;"),
    .init("rtt", "uma medida de 0 não conta como a primeira", "if (this.smoothed === null)", "if (!this.smoothed)"),
    .init("rtt", "os limites só valem para a primeira medida",
          "    this.current = this.clamp(this.smoothed + 4 * this.variation);",
          "    const ms = this.smoothed + 4 * this.variation;\n    this.current = this.variation === rtt / 2 && this.smoothed === rtt ? this.clamp(ms) : ms;"),

    .init("congestion", "nunca sai da partida lenta", "if (this.cwnd < this.ssthresh) {", "if (true) {"),
    .init("congestion", "corta a cada repetido depois do terceiro", "if (this.duplicates !== 3) return;", "if (this.duplicates < 3) return;"),
    .init("congestion", "metade da cwnd, e não do que está em voo", "Math.floor(inFlight / 2)", "Math.floor(this.cwnd / 2)"),
    .init("congestion", "sem o mínimo de 2", "Math.max(Math.floor(inFlight / 2), 2)", "Math.floor(inFlight / 2)"),
    .init("congestion", "timeout tratado como três repetidos", "this.cut(inFlight);\n    this.cwnd = 1;", "this.cwnd = this.cut(inFlight);"),
    .init("congestion", "ack novo não zera os repetidos", "onAck(): void {\n    this.duplicates = 0;", "onAck(): void {"),
    .init("congestion", "o timeout não zera os repetidos", "this.cwnd = 1;\n    this.duplicates = 0;", "this.cwnd = 1;"),
    .init("congestion", "o corte guarda os acks contados", "this.credit = 0;\n    return this.ssthresh;", "return this.ssthresh;"),
    .init("congestion", "conta os acks sem recomeçar", "this.credit = 0;\n    this.cwnd++;", "this.cwnd++;"),
    .init("congestion", "depois do timeout bastam dois repetidos", "this.cwnd = 1;\n    this.duplicates = 0;", "this.cwnd = 1;\n    this.duplicates = 1;"),
    .init("congestion", "o timeout guarda os acks contados",
          "    this.cut(inFlight);\n    this.cwnd = 1;",
          "    const credit = this.credit;\n    this.cut(inFlight);\n    this.credit = credit;\n    this.cwnd = 1;"),
    .init("congestion", "um ack repetido descarta os acks contados", "    this.duplicates++;", "    this.duplicates++;\n    this.credit = 0;"),
    // Bits and bytes.
    .init("hex", "a byte below 16 with a single digit", ".toString(16).padStart(2, '0')", ".toString(16)"),
    .init("hex", "bits without the zeros in front", ".toString(2).padStart(8, '0')", ".toString(2)"),
    .init("hex", "bytes with no space between them", ".join(' ')", ".join('')"),
    .init("hex", "half a byte is accepted", "if (digits.length % 2 !== 0) throw", "if (false) throw"),
    .init("hex", "a letter that is not hexadecimal is accepted", "if (!/^[0-9a-f]*$/i.test(digits)) throw", "if (false) throw"),
    .init("flags", "one bit of the mask is enough", "(byte & mask) === mask", "(byte & mask) !== 0"),
    .init("flags", "adding instead of turning on", "byte | mask", "byte + mask"),
    .init("flags", "subtracting instead of turning off", "byte & ~mask", "byte - mask"),
    .init("flags", "clearing by toggling", "byte & ~mask", "byte ^ mask"),
    .init("flags", "toggling only turns on", "byte ^ mask", "byte | mask"),
    .init("fields", "the high half stays in place", "byte >>> 4", "byte & 0xf0"),
    .init("fields", "the low half with 3 bits", "byte & 0x0f", "byte & 0x07"),
    .init("fields", "the halves swapped", "(high << 4) | low", "(low << 4) | high"),
    .init("fields", "bit 0 is the rightmost one", "(7 - (i % 8))", "(i % 8)"),
    .init("fields", "32 bits come out negative", "value * 2 + bit", "(value << 1) | bit"),
    .init("integers", "the low byte first", "[(n >>> 8) & 0xff, n & 0xff]", "[n & 0xff, (n >>> 8) & 0xff]"),
    .init("integers", "always reads from the start", "bytes[at] * 256 + bytes[at + 1]", "bytes[0] * 256 + bytes[1]"),
    .init("integers", "32 bits come out negative", "readU16(bytes, at) * 65536 + readU16(bytes, at + 2)", "(readU16(bytes, at) << 16) | readU16(bytes, at + 2)"),
    .init("integers", "the card's order read as the network's", "bytes[at] + bytes[at + 1] * 256", "bytes[at] * 256 + bytes[at + 1]"),
    .init("integers", "the high byte is not cut", "(n >>> 8) & 0xff, n & 0xff];\n}\n\nfunction readU16(", "(n >>> 8) & 0xff, n];\n}\n\nfunction readU16("),
    // The driver.
    .init("ring", "the owner changes before the buffer is there", "slot.buffer = buffer;\n    slot.length = buffer.length;", "slot.owner = 'card';\n    slot.buffer = buffer;\n    slot.length = buffer.length;"),
    .init("ring", "a full ring overwrites", "if (this.free() === 0) return false;", ""),
    .init("ring", "an empty slot is taken for a returned one", "if (this.posted === 0) return null;", ""),
    .init("ring", "takes back what the card still has", "if (slot.owner === 'card') return null;", ""),
    .init("ring", "the length of the buffer, not of the slot", "length: slot.length", "length: slot.buffer!.length"),
    .init("ring", "does not go around", "this.next = (this.next + 1) % this.slots.length;", "this.next = Math.min(this.next + 1, this.slots.length - 1);"),
    .init("ring", "the buffer stays in the slot", "    slot.buffer = null;\n", ""),
    .init("startcard", "accepts everything the card offers", "card.readFeatures() & (FEATURE_MAC | FEATURE_MTU)", "card.readFeatures()"),
    .init("startcard", "accepts what the card does not offer", "card.acceptFeatures(features)", "card.acceptFeatures(FEATURE_MAC | FEATURE_MTU)"),
    .init("startcard", "does not reset", "  card.writeStatus(0);\n", ""),
    .init("startcard", "does not look at the refusal", "(card.readStatus() & FEATURES_OK) === 0 || ", ""),
    .init("startcard", "goes on without an address", " || (features & FEATURE_MAC) === 0", ""),
    .init("startcard", "MTU in network order", "card.readConfig(CONFIG_MTU) + card.readConfig(CONFIG_MTU + 1) * 256", "card.readConfig(CONFIG_MTU) * 256 + card.readConfig(CONFIG_MTU + 1)"),
    .init("startcard", "reads an MTU that was not agreed on", "(features & FEATURE_MTU) !== 0", "true"),
    .init("startcard", "each step erases the previous one", "card.writeStatus(ACKNOWLEDGE | DRIVER);", "card.writeStatus(DRIVER);"),
    .init("startcard", "does not say that it failed", "    card.writeStatus(card.readStatus() | FAILED);\n", ""),
    .init("transmit", "without the card's header", "[...new Array(CARD_HEADER).fill(0), ...frame]", "[...frame]"),
    .init("transmit", "the doorbell before the frame", "this.ring.post([...new Array(CARD_HEADER).fill(0), ...frame]);\n    this.notify();", "this.notify();\n    this.ring.post([...new Array(CARD_HEADER).fill(0), ...frame]);"),
    .init("transmit", "does not stop on the last slot", "    if (this.ring.free() === 0) this.stopped = true;\n", ""),
    .init("transmit", "wakes before it changes the state", "this.stopped = false;\n      this.wake();", "this.wake();\n      this.stopped = false;"),
    .init("transmit", "wakes on every interrupt", "if (this.stopped && this.ring.free() > 0)", "if (this.ring.free() > 0)"),
    .init("transmit", "wakes with no room", "if (this.stopped && this.ring.free() > 0)", "if (this.stopped)"),
    .init("transmit", "counts the card's header", "done.length - CARD_HEADER", "done.length"),
    .init("transmit", "takes back one per interrupt", "for (let done = this.ring.reclaim(); done; done = this.ring.reclaim())", "for (let done = this.ring.reclaim(); done; done = null)"),
    .init("receive", "delivers the whole buffer", "done.buffer.slice(CARD_HEADER, done.length)", "done.buffer.slice(CARD_HEADER)"),
    .init("receive", "delivers the card's header", "done.buffer.slice(CARD_HEADER, done.length)", "done.buffer.slice(0, done.length)"),
    .init("receive", "believes a small length", "done.length < MIN_RECEIVED || ", ""),
    .init("receive", "believes a large length", " || done.length > this.bufferSize", ""),
    .init("receive", "ignores the limit", "while (taken < limit)", "while (true)"),
    .init("receive", "does not post new buffers", "    this.fill();\n    return taken;", "    return taken;"),
    .init("receive", "one buffer for every slot", "    let posted = 0;\n    while (this.ring.free() > 0) {\n      this.ring.post(new Array(this.bufferSize).fill(0));", "    let posted = 0;\n    const buffer = new Array(this.bufferSize).fill(0);\n    while (this.ring.free() > 0) {\n      this.ring.post(buffer);"),
    .init("receive", "warns for each buffer", "      posted++;\n    }\n    if (posted > 0) this.notify();", "      posted++;\n      this.notify();\n    }"),
    .init("receive", "a bad frame stops the round", "        this.errors++;\n        continue;", "        this.errors++;\n        break;"),
    .init("poll", "does not look again after turning it on", "    if (this.line.hasWork()) this.begin();\n", ""),
    .init("poll", "looks before turning it on", "    this.scheduled = false;\n    this.line.enable();", "    this.scheduled = false;\n    if (this.line.hasWork()) { this.begin(); return taken; }\n    this.line.enable();\n    return taken;"),
    .init("poll", "turns it on with the budget used up", "      this.schedule();\n      return taken;", "      this.line.enable();\n      this.schedule();\n      return taken;"),
    .init("poll", "two turns at the same time", "    if (this.scheduled) return;\n", ""),
    .init("poll", "never rests", "    this.scheduled = false;\n", ""),
    .init("poll", "leaves the interrupt on", "    this.line.disable();\n", ""),
    .init("poll", "takes the frames inside the interrupt", "    if (this.scheduled) return;\n    this.begin();", "    if (this.scheduled) return;\n    this.receive(64);\n    this.begin();"),
    // The protocols in bytes.
    .init("ethernet", "source and destination swapped", "...macBytes(frame.dst), ...macBytes(frame.src)", "...macBytes(frame.src), ...macBytes(frame.dst)"),
    .init("ethernet", "no filler", "  while (payload.length < 46) payload.push(0);\n", ""),
    .init("ethernet", "fills the caller's list", "const payload = [...frame.payload];", "const payload = frame.payload;"),
    .init("ethernet", "the minimum counts the header", "payload.length < 46", "payload.length < 60"),
    .init("ethernet", "a cut header is accepted", "if (bytes.length < 14) return null;", ""),
    .init("ethernet", "an ARP must have exactly 28 bytes", "if (bytes.length < 28)", "if (bytes.length !== 28)"),
    .init("ethernet", "an unknown operation is a reply", "  if (op !== 1 && op !== 2) return null;\n", ""),
    .init("ethernet", "does not check the hardware", "readU16(bytes, 0) !== 1 || ", ""),
    .init("ethernet", "every message is a request", "message.op === 'request' ? 1 : 2", "1"),
    .init("ipv4", "the length without the header", "writeU16(20 + packet.payload.length)", "writeU16(packet.payload.length)"),
    .init("ipv4", "the sum covers the payload", "internetChecksum(header)", "internetChecksum([...header, ...packet.payload])"),
    .init("ipv4", "delivers the filler", "bytes.slice(header, total)", "bytes.slice(header)"),
    .init("ipv4", "every header has 20 bytes", "const header = (bytes[0] & 0x0f) * 4;", "const header = 20;"),
    .init("ipv4", "does not check the sum", "  if (!checksumHolds(bytes.slice(0, header))) return null;\n", ""),
    .init("ipv4", "any version", " || bytes[0] >>> 4 !== 4", ""),
    .init("ipv4", "a packet that was cut", " || total > bytes.length", ""),
    .init("ipv4", "a header that is too small", "header < 20 || ", ""),
    .init("ping", "the sum covers only the header", "internetChecksum(sealed)", "internetChecksum(sealed.slice(0, 8))"),
    .init("ping", "the answer keeps the old sum", "return sealICMP([0, 0, 0, 0, ...message.slice(4)]);", "return [0, 0, ...message.slice(2)];"),
    .init("ping", "answers an answer", "message[0] !== 8 || ", ""),
    .init("ping", "answers what arrived damaged", " || !checksumHolds(message)) return null;\n  return sealICMP", ") return null;\n  return sealICMP"),
    .init("ping", "reads the error's own numbers", "id: readU16(ping, 4), sequence: readU16(ping, 6)", "id: readU16(message, 4), sequence: readU16(message, 6)"),
    .init("ping", "the quoted header has 20 bytes", "quoted.slice((quoted[0] & 0x0f) * 4)", "quoted.slice(20)"),
    .init("ping", "an error about anything", " || quoted[9] !== PROTOCOL_ICMP", ""),
    .init("ping", "expired and unreachable swapped", "message[0] === 11 ? 'expired' : 'unreachable'", "message[0] === 3 ? 'expired' : 'unreachable'"),
    .init("udp", "the length without the header", "const length = 8 + datagram.payload.length;", "const length = datagram.payload.length;"),
    .init("udp", "no pseudo-header", "internetChecksum([...udpPseudoHeader(src, dst, length), ...bytes]) || 0xffff", "internetChecksum(bytes) || 0xffff"),
    .init("udp", "a sum of zero goes as zero", " || 0xffff", ""),
    .init("udp", "refuses a datagram with no checksum", "readU16(own, 6) !== 0 && ", ""),
    .init("udp", "never checks", "if (readU16(own, 6) !== 0 && !checksumHolds([...udpPseudoHeader(src, dst, length), ...own])) return null;", ""),
    .init("udp", "keeps the bytes left over", "const own = bytes.slice(0, length);", "const own = bytes;"),
    .init("udp", "believes the length", "if (length < 8 || length > bytes.length) return null;", ""),
    .init("dns", "the name with its dots", "name.split('.').flatMap(label => [label.length, ...textBytes(label)])", "[name.length, ...textBytes(name)]"),
    .init("dns", "no zero at the end of the name", "...labels, 0, ...writeU16(1)", "...labels, ...writeU16(1)"),
    .init("dns", "a pointer goes on like a name", "if (bytes[at] >= 0xc0) return at + 2;", "if (bytes[at] >= 0xc0) return at + 1;"),
    .init("dns", "any record is an address", "type === 1 && size === 4", "true"),
    .init("dns", "every record has 4 bytes", "at += 10 + size;", "at += 14;"),
    .init("dns", "does not check the id", "readU16(bytes, 0) !== id || ", ""),
    .init("dns", "takes a question for an answer", " || (bytes[2] & 0x80) === 0", ""),
    .init("dns", "only the first address", "if (type === 1 && size === 4) addresses.push(", "if (type === 1 && size === 4 && addresses.length === 0) addresses.push("),
    .init("dns", "a cut address goes through", "    if (at + 10 + size > bytes.length) return null;\n", ""),
    .init("tcpbytes", "the header length in the low half", "5 << 4, flags", "5, flags"),
    .init("tcpbytes", "an ackno of 0 is no ack", "if (receiver.ackno !== null) flags |= ACK;", "if (receiver.ackno) flags |= ACK;"),
    .init("tcpbytes", "only the sender resets", "sender.RST || receiver.RST", "sender.RST"),
    .init("tcpbytes", "no PSH", "  if (sender.payload.length > 0) flags |= PSH;\n", ""),
    .init("tcpbytes", "ackno without the ACK flag", "(flags & ACK) !== 0 ? readU32(bytes, 8) : null", "readU32(bytes, 8)"),
    .init("tcpbytes", "options read as data", "bytesText(bytes.slice(header))", "bytesText(bytes.slice(20))"),
    .init("tcpbytes", "does not check the sum", "  if (tcpChecksum(src, dst, bytes) !== 0) return null;\n", ""),
    .init("tcpbytes", "believes the header length", "  if (header < 20 || header > bytes.length) return null;\n", ""),
]

@Test func everyCheckpointHasWrongAnswers() {
    for checkpoint in books[.en]!.flatMap(\.checkpoints) {
        #expect(wrongAnswers.filter { $0.checkpoint == checkpoint.id }.count >= 4, "\(checkpoint.id)")
    }
}

/// Each checkpoint's tests reject wrong answers a learner would write, in both languages.
@Test(arguments: wrongAnswers, AppLanguage.allCases)
func wrongAnswerIsRejected(_ wrong: WrongAnswer, language: AppLanguage) async throws {
    let checkpoint = try #require(checkpoint(wrong.checkpoint, language))
    let code = checkpoint.solution.replacingOccurrences(of: wrong.find, with: wrong.replace)
    try #require(code != checkpoint.solution, "the solution changed: adjust the snippet of \"\(wrong.mistake)\"")
    switch await runner.pieces.test(checkpoint, code: code, language: language) {
    case .ran(let runs):
        #expect(runs.contains { !$0.passed }, "passed every test")
    case .compileFailed(let error):
        Issue.record("the variation does not compile: \(error.message)")
    case .failed(let message):
        Issue.record("the tests did not run: \(message)")
    }
}

/// With no piece in the file, no test passes: not even one that expects an error.
@Test(arguments: AppLanguage.allCases)
func anEmptyFilePassesNothing(language: AppLanguage) async throws {
    for checkpoint in books[language]!.flatMap(\.checkpoints) {
        guard case .ran(let runs) = await runner.pieces.test(checkpoint, code: "// \n", language: language) else {
            Issue.record("\(checkpoint.id): the tests did not run")
            continue
        }
        #expect(runs.filter(\.passed).map(\.name) == [], "\(checkpoint.id)")
    }
}

/// A wrong name threw ReferenceError, and the malformed request tests took it for the rejection.
@Test(arguments: AppLanguage.allCases)
func aTypoIsNotARefusal(language: AppLanguage) async throws {
    let line = try #require(checkpoint("requestline", language))
    let typo = line.solution.replacingOccurrences(of: "const parts", with: "const pieces")
    try #require(typo != line.solution, "the solution changed: adjust the snippet")
    guard case .ran(let runs) = await runner.pieces.test(line, code: typo, language: language) else {
        Issue.record("the tests did not run")
        return
    }
    #expect(runs.allSatisfy { !$0.passed })
    let errors = runs.compactMap { $0.firstFailure?.error }
    #expect(errors.count == runs.count && errors.allSatisfy { $0.contains("parts") }, "\(errors)")

    // Rejecting with a TypeError is still accepted.
    let typed = line.solution.replacingOccurrences(of: "new Error(", with: "new TypeError(")
    guard case .ran(let kept) = await runner.pieces.test(line, code: typed, language: language) else {
        Issue.record("the tests did not run")
        return
    }
    #expect(kept.allSatisfy { $0.passed })
}
