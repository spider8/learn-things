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

/// Uma resposta errada mas plausível: a solução de referência com um trecho trocado.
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

    .init("router", "a primeira rota que casa", "hit && (!best || r.length > best.length)", "hit && !best"),
    .init("router", "não desconta o TTL", "dgram.ttl -= 1;", ""),
    .init("router", "encaminha com TTL 1", "dgram.ttl <= 1", "dgram.ttl <= 0"),
    .init("router", "a rota padrão /0 não casa", "r.length === 0 || ", ""),
    .init("router", "ignora o próximo salto", "best.nextHop ?? dgram.dst", "dgram.dst"),
    .init("router", "compara o destino com o prefixo sem máscara", "(dst ^ r.prefix) >>> (32 - r.length) === 0", "dst - (dst % 2 ** (32 - r.length)) === r.prefix"),

    .init("requestline", "aceita método minúsculo", "if (!/^[A-Z]+$/.test(method))", "if (method === '')"),
    .init("requestline", "aceita método vazio", "/^[A-Z]+$/", "/^[A-Z]*$/"),
    .init("requestline", "aceita HTTP/1.0", "if (version !== 'HTTP/1.1')", "if (!version.startsWith('HTTP/'))"),
    .init("requestline", "não consome o CRLF", "consumed: end + 2 }", "consumed: end }"),
    .init("requestline", "guarda a versão com o prefixo", "version: '1.1' }", "version }"),
    .init("requestline", "aceita partes demais", "if (parts.length !== 3)", "if (parts.length < 3)"),
    .init("requestline", "aceita alvo vazio", "if (target === '') throw new Error('empty request target');", ""),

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

    .init("request", "ignora o Content-Length", "if (done) this.state = this.contentLength() > 0 ? 'body' : 'done';", "if (done) this.state = 'done';"),
    .init("request", "o corpo engole o buffer inteiro", "const take = this.buffer.slice(0, missing);", "const take = this.buffer;"),
    .init("request", "aceita corpo maior que o anunciado", "if (this.state === 'done' && this.buffer.length > 0) throw new Error('body longer than Content-Length');", ""),
    .init("request", "um passo por push", "while (this.state !== 'done') {", "for (let i = 0; i < 1 && this.state !== 'done'; i++) {"),
    .init("request", "Content-Length com parseInt", "if (!/^\\d+$/.test(value)) throw", "if (Number.isNaN(parseInt(value))) throw"),
    .init("request", "Content-Length com sinal", "if (!/^\\d+$/.test(value)) throw", "if (!Number.isInteger(Number(value))) throw"),
    .init("request", "o body só aparece quando chega inteiro", "const take = this.buffer.slice(0, missing);", "if (this.buffer.length < missing) return 0;\n        const take = this.buffer.slice(0, missing);"),
    .init("request", "Content-Length só confere o começo", "/^\\d+$/", "/^\\d+/"),
    .init("request", "o que falta do corpo ignora o que já chegou", "this.contentLength() - this.req.body.length", "this.contentLength()"),

    .init("response", "frase de status sempre OK", "(REASONS[code] ?? '')", "'OK'"),
    .init("response", "cabeçalhos sem a linha vazia", "this.out.push(text + CRLF);", "this.out.push(text);"),
    .init("response", "corpo antes dos cabeçalhos", "this.expect('body');", ""),
    .init("response", "linha de status com LF", "(REASONS[code] ?? '') + CRLF", "(REASONS[code] ?? '') + '\\n'"),
    .init("response", "padrão sem Connection: close", "h.set('Connection', 'close');", ""),

    .init("chunked", "tamanho em decimal", "data.length.toString(16)", "String(data.length)"),
    .init("chunked", "manda o pedaço vazio", "if (data.length === 0) return;", ""),
    .init("chunked", "fim sem o CRLF final", "this.writer.writeBody(text + CRLF);", "this.writer.writeBody(text);"),
    .init("chunked", "esquece os trailers", "for (const [name, value] of trailers?.entries() ?? []) text += name + ': ' + value + CRLF;", ""),

    .init("server", "pedido malformado sem 400", "} catch {\n      return this.fail(400, 'Bad Request');", "} catch {\n      return this.close();"),
    .init("server", "handler quebrado sem 500", "if (!wrote) return this.fail(500, 'Internal Server Error');", ""),
    .init("server", "pedido cortado fecha calado", "if (this.received > 0) return this.fail(400, 'Bad Request');", ""),
    .init("server", "continua depois de responder", "if (this.finished || data.length === 0) return;", "if (data.length === 0) return;"),
    .init("server", "responde antes do pedido completo", "if (!this.parser.done()) return;", ""),
    .init("server", "end sem dados não marca como fechado", "if (this.received > 0) return this.fail(400, 'Bad Request');\n    this.close();", "if (this.received > 0) return this.fail(400, 'Bad Request');\n    this.out.close();"),
    .init("server", "um byte só não conta como pedido", "if (this.received > 0) return", "if (this.received > 1) return"),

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

    .init("checksum", "um vai-um só", "while (sum > 0xffff) sum = (sum & 0xffff) + (sum >>> 16);", "sum = ((sum & 0xffff) + (sum >>> 16)) & 0xffff;"),
    .init("checksum", "joga fora o vai-um", "while (sum > 0xffff) sum = (sum & 0xffff) + (sum >>> 16);", "sum &= 0xffff;"),
    .init("checksum", "bytes trocados na palavra", "bytes[i] * 256 + (bytes[i + 1] ?? 0)", "bytes[i] + (bytes[i + 1] ?? 0) * 256"),
    .init("checksum", "o byte que sobra vai para baixo", "bytes[i] * 256 + (bytes[i + 1] ?? 0)", "(i + 1 < bytes.length ? bytes[i] * 256 + bytes[i + 1] : bytes[i])"),
    .init("checksum", "não vira os bits", "return 0xffff - onesComplementSum(bytes);", "return onesComplementSum(bytes);"),
    .init("checksum", "sem os endereços no pseudocabeçalho", "...address(src), ...address(dst), 0, 6", "0, 6"),
    .init("checksum", "tamanho em um byte só", "[segment.length >>> 8, segment.length & 0xff]", "[0, segment.length & 0xff]"),

    .init("rtt", "a média antes da variação",
          "this.variation = (3 / 4) * this.variation + (1 / 4) * Math.abs(this.smoothed - rtt);", "this.smoothed = (7 / 8) * this.smoothed + (1 / 8) * rtt;\n      this.variation = (3 / 4) * this.variation + (1 / 4) * Math.abs(this.smoothed - rtt);\n      this.smoothed = (this.smoothed - (1 / 8) * rtt) / (7 / 8);"),
    .init("rtt", "diferença sem módulo", "Math.abs(this.smoothed - rtt)", "(rtt - this.smoothed)"),
    .init("rtt", "mede a retransmissão", "if (retransmitted) return;", ""),
    .init("rtt", "a retransmissão desfaz a dobra", "if (retransmitted) return;", "if (retransmitted) {\n      if (this.smoothed !== null) this.current = this.clamp(this.smoothed + 4 * this.variation);\n      return;\n    }"),
    .init("rtt", "o mínimo entra na média", "this.smoothed = rtt;", "this.smoothed = Math.max(rtt, this.minRTO);"),
    .init("rtt", "a dobra não tem teto", "Math.min(this.current * 2, this.maxRTO)", "this.current * 2"),
    .init("rtt", "a primeira medida sem variação", "this.variation = rtt / 2;", "this.variation = 0;"),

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
]

@Test func everyCheckpointHasWrongAnswers() {
    for checkpoint in books[.en]!.flatMap(\.checkpoints) {
        #expect(wrongAnswers.filter { $0.checkpoint == checkpoint.id }.count >= 4, "\(checkpoint.id)")
    }
}

/// Os testes de cada checkpoint recusam respostas erradas que um aluno escreveria, nos dois idiomas.
@Test(arguments: wrongAnswers, AppLanguage.allCases)
func wrongAnswerIsRejected(_ wrong: WrongAnswer, language: AppLanguage) async throws {
    let checkpoint = try #require(checkpoint(wrong.checkpoint, language))
    let code = checkpoint.solution.replacingOccurrences(of: wrong.find, with: wrong.replace)
    try #require(code != checkpoint.solution, "a solução mudou: ajuste o trecho de \"\(wrong.mistake)\"")
    switch await runner.pieces.test(checkpoint, code: code, language: language) {
    case .ran(let runs):
        #expect(runs.contains { !$0.passed }, "passou em todos os testes")
    case .compileFailed(let error):
        Issue.record("a variação não compila: \(error.message)")
    case .failed(let message):
        Issue.record("os testes não rodaram: \(message)")
    }
}

/// Sem nenhuma peça no arquivo, nenhum teste passa: nem o que espera um erro.
@Test(arguments: AppLanguage.allCases)
func anEmptyFilePassesNothing(language: AppLanguage) async throws {
    for checkpoint in books[language]!.flatMap(\.checkpoints) {
        guard case .ran(let runs) = await runner.pieces.test(checkpoint, code: "// \n", language: language) else {
            Issue.record("\(checkpoint.id): os testes não rodaram")
            continue
        }
        #expect(runs.filter(\.passed).map(\.name) == [], "\(checkpoint.id)")
    }
}

/// Um nome errado lançava ReferenceError, e os testes de pedido malformado o tomavam pela recusa.
@Test(arguments: AppLanguage.allCases)
func aTypoIsNotARefusal(language: AppLanguage) async throws {
    let line = try #require(checkpoint("requestline", language))
    let typo = line.solution.replacingOccurrences(of: "const parts", with: "const pieces")
    try #require(typo != line.solution, "a solução mudou: ajuste o trecho")
    guard case .ran(let runs) = await runner.pieces.test(line, code: typo, language: language) else {
        Issue.record("os testes não rodaram")
        return
    }
    #expect(runs.allSatisfy { !$0.passed })
    let errors = runs.compactMap { $0.firstFailure?.error }
    #expect(errors.count == runs.count && errors.allSatisfy { $0.contains("parts") }, "\(errors)")

    // Recusar com um TypeError continua valendo.
    let typed = line.solution.replacingOccurrences(of: "new Error(", with: "new TypeError(")
    guard case .ran(let kept) = await runner.pieces.test(line, code: typed, language: language) else {
        Issue.record("os testes não rodaram")
        return
    }
    #expect(kept.allSatisfy { $0.passed })
}
