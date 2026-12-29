import Foundation
import LearnCore

/// O que o app sugere quando um script termina com outro código ou passa do prazo. A sugestão sai do próprio teste: o
/// comando que ele manda rodar diz de quem é o código esperado, e quanto tempo de espera ele traz.
public enum TestAdvice {
    /// - usesGrep: o script do aluno chama o `grep`, que termina com 1 quando não acha nada.
    public static func status(expected rule: ExitRule, got: Int32, test: ProgramTest?, usesGrep: Bool, in lang: AppLanguage) -> String {
        guard case .code(let expected) = rule else {
            return lang.t("In this test something goes wrong, and whoever called the script has to find out: any status other than 0 will do. Let the failure of the command stop the script, or give `exit` the number you prefer.",
                          "Neste teste algo dá errado, e quem chamou o script precisa saber: serve qualquer código diferente de 0. Deixe a falha do comando parar o script, ou dê ao `exit` o número que preferir.")
        }
        if let signal = signal(expected) {
            return lang.t("\(expected) is 128 + \(signal.number): the status of a script killed by \(signal.name). The script received the signal and has to stop there, but it ended with \(got).",
                          "\(expected) é 128 + \(signal.number): o código de um script encerrado pelo \(signal.name). O script recebeu o sinal e tem de parar ali, mas terminou com \(got).")
        }
        if got >= 128 {
            return lang.t("A code above 128 means the script was killed by a signal (\(got - 128)).", "Um código acima de 128 quer dizer que o script foi morto por um sinal (\(got - 128)).")
        }
        if expected == 0 {
            return lang.t("A script's status is that of its last command, or the number given to `exit`. Something at the end failed, or an `exit` with a number other than 0 ran.",
                          "O código de um script é o do último comando, ou o número dado ao `exit`. Algo no fim falhou, ou rodou um `exit` com número diferente de 0.")
        }
        if let test, comesFromTheTest(expected, test) {
            return lang.t("In this test, the \(expected) is the status of the command your script receives, and it changes from one command to another. Pass on whatever comes: leave the command for last, or keep its `$?` and give it to `exit`.",
                          "Neste teste, o \(expected) é o código do comando que o seu script recebe, e muda de um comando para outro. Repasse o que vier: deixe o comando por último, ou guarde o `$?` dele e o dê ao `exit`.")
        }
        if expected == 1, usesGrep {
            return lang.t("A script's status is that of its last command, or the number given to `exit`. The 1 this test expects can come from a command (`grep` ends with 1 when it finds nothing) or from an `exit 1` at the right point.",
                          "O código de um script é o do último comando, ou o número dado ao `exit`. O 1 que este teste espera pode vir de um comando (o `grep` termina com 1 quando não acha nada) ou de um `exit 1` no ponto certo.")
        }
        return lang.t("This test expects the script to signal the problem: `exit \(expected)` at the right point.",
                      "Este teste espera que o script avise o problema: `exit \(expected)` no ponto certo.")
    }

    /// Quando as esperas que o teste pede só cabem no prazo se correm juntas. Nulo, se o motivo é outro.
    public static func timeout(test: ProgramTest?, limit: Int, in lang: AppLanguage) -> String? {
        guard let test else { return nil }
        let waits = test.args.flatMap { $0.matches(of: /\bsleep\s+(\d+(?:\.\d+)?)/) }.compactMap { Double($0.1) }
        let total = waits.reduce(0, +)
        guard waits.count > 1, total >= Double(limit), waits.allSatisfy({ $0 < Double(limit) }) else { return nil }
        let sum = total.formatted(.number.precision(.fractionLength(0...1)).locale(lang.locale))
        return lang.t("The \(waits.count) commands in this test wait \(sum) s in all: run one after the other, they don't fit in the time limit. Start them all in the background, with `&`, and only then wait for them.",
                      "Os \(waits.count) comandos deste teste esperam \(sum) s ao todo: um depois do outro, não cabem no prazo. Comece todos em segundo plano, com `&`, e só então espere por eles.")
    }

    /// Um comando que o teste entrega ao script já termina com este código.
    private static func comesFromTheTest(_ status: Int32, _ test: ProgramTest) -> Bool {
        (test.args + test.files.values).contains { $0.matches(of: /\bexit\s+(\d+)\b/).contains { Int32($0.1) == status } }
    }

    private static func signal(_ status: Int32) -> (number: Int32, name: String)? {
        let names: [Int32: String] = [SIGHUP: "HUP", SIGINT: "INT", SIGKILL: "KILL", SIGPIPE: "PIPE", SIGTERM: "TERM"]
        return names[status - 128].map { (status - 128, $0) }
    }
}
