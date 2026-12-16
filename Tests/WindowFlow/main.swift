import Foundation
import ApplicationServices
import HangulCore

// Real run loop and production intervals. No mouse or keyboard from the Mac.
let start = ProcessInfo.processInfo.systemUptime
func note(_ message: String) {
    let elapsed = ProcessInfo.processInfo.systemUptime - start
    print(String(format: "%.2f s  %@", elapsed, message))
    fflush(stdout)
}
func advance(_ seconds: Double) {
    let end = Date(timeIntervalSinceNow: seconds)
    while Date() < end { RunLoop.main.run(until: min(end, Date(timeIntervalSinceNow: 0.05))) }
}
func waitFor(_ message: String, timeout: Double = 3, _ condition: () -> Bool) {
    let end = Date(timeIntervalSinceNow: timeout)
    while !condition() && Date() < end { advance(0.05) }
    guard condition() else {
        note("FALHA  \(message). Principal \(LabelPanel.main ?? "–"), sugestão \(LabelPanel.suggestion ?? "–"), prática \(LabelPanel.card ?? "–"), rodadas \(AXBridge.rounds).")
        exit(1)
    }
    note(message)
}
func bundle(_ path: String) -> String? {
    guard ProcessInfo.processInfo.environment["HANGUL_CHECK_LOCAL_PACKS"] == "1",
          FileManager.default.fileExists(atPath: path) else { return nil }
    return path
}

let prefs = Preferences()
let coach = Coach(prefs)
let apps = NSWorkspace.shared
coach.start()
apps.activate(3001, "com.google.Chrome", bundle("/Applications/Google Chrome.app"))
advance(0.35)
precondition(AXBridge.rounds == 0 && LabelPanel.card == nil)
// Only change the in-memory fixture. The test cannot request TCC access.
prefs.trusted = true
coach.refresh()
waitFor("Chrome simulado recebeu uma sugestão ao assumir o foco") { LabelPanel.suggestion != nil }
let first = LabelPanel.suggestion
MouseMonitor.current?.onStop?(Pointer.position)
advance(5)
waitFor("A mesma palavra continuou depois de 5 s e de apontar para uma área vazia") {
    LabelPanel.suggestion == first && AXBridge.rounds == 1 && AXBridge.checks >= 1
}
advance(23)
waitFor("A sugestão permaneceu durante o intervalo") {
    LabelPanel.suggestion == first && AXBridge.rounds == 1 && (5...8).contains(AXBridge.checks)
}
waitFor("O relógio trocou a palavra sem clique", timeout: 6) {
    AXBridge.rounds == 2 && LabelPanel.suggestion != first && LabelPanel.suggestion != nil
}
AXReader.open = true
AXBridge.current?.onEvent?(6, kAXMenuOpenedNotification)
advance(4)
waitFor("O menu continua traduzido depois do antigo tempo de expiração") {
    LabelPanel.main == "파일" && LabelPanel.suggestion == "열기"
}
Pointer.position = CGPoint(x: 114, y: 41)
MouseMonitor.current?.onMove?(Pointer.position)
MouseMonitor.current?.onStop?(Pointer.position)
waitFor("Apontar para o item o tornou a palavra principal") { LabelPanel.main == "열기" }
Pointer.position = CGPoint(x: 210, y: 65)
MouseMonitor.current?.onMove?(Pointer.position)
MouseMonitor.current?.onStop?(Pointer.position)
waitFor("Ao sair do item, a dica do menu reapareceu") {
    LabelPanel.main == "파일" && LabelPanel.suggestion == "열기"
}
advance(27.5)
waitFor("O menu segue traduzido após 31 segundos, sem uma rodada da janela por cima") {
    LabelPanel.main == "파일" && LabelPanel.suggestion == "열기" && AXBridge.rounds == 2
}
AXReader.open = false // Simulate a missing AXMenuClosed.
waitFor("A janela recuperou a sugestão sem outra interação", timeout: 4) {
    LabelPanel.suggestion != nil && LabelPanel.suggestion != "열기" && LabelPanel.main == nil
}
prefs.extra = false
AXReader.open = true
AXBridge.current?.onEvent?(6, kAXMenuOpenedNotification)
waitFor("O menu também funciona com as sugestões de vizinhos desligadas") {
    LabelPanel.main == "파일" && LabelPanel.suggestion == nil
}
AXReader.open = false
waitFor("A janela voltou sem notificação de fechamento ou vizinho verde", timeout: 4) {
    LabelPanel.suggestion != nil && LabelPanel.main == nil
}
prefs.extra = true
AXReader.buttons = ["New thread", "Add project"]
apps.activate(3002, "com.t3tools.t3code", bundle("/Applications/T3 Code (Beta).app"))
waitFor("T3 simulado recebeu um botão dentro do AXWebArea") {
    ["새 스레드", "프로젝트 추가"].contains(LabelPanel.suggestion ?? "")
}
AXReader.buttons = []
MouseMonitor.current?.onInvalidate?()
waitFor("O botão removido deu lugar a um cartão") { LabelPanel.card != nil && LabelPanel.suggestion == nil }
let card = LabelPanel.card
advance(1.2)
waitFor("Segunda tentativa preservou o mesmo cartão") { LabelPanel.card == card }
coach.suggestNow()
waitFor("Sugerir agora trocou o cartão") { LabelPanel.card != nil && LabelPanel.card != card }
prefs.practice = false
AXReader.buttons = ["New thread"]
coach.suggestNow()
waitFor("Uma única opção válida apareceu com o cartão desligado") {
    LabelPanel.suggestion == "새 스레드" && LabelPanel.card == nil
}
let before = AXBridge.rounds
let verified = AXBridge.checks
coach.suggestNow()
waitFor("A renovação reconfirmou a única opção em vez de apagá-la") {
    AXBridge.rounds > before && AXBridge.checks > verified && LabelPanel.suggestion == "새 스레드"
}
prefs.practice = true
prefs.menusOnly = true
coach.refresh()
advance(1)
waitFor("Apenas menus retira os cartões e as etiquetas automáticas") {
    LabelPanel.suggestion == nil && LabelPanel.main == nil && LabelPanel.card == nil
}
prefs.menusOnly = false
prefs.onSwitch = false
coach.refresh()
coach.suggestNow()
waitFor("Sugerir agora funciona com as sugestões na troca de app desligadas") { LabelPanel.suggestion != nil || LabelPanel.card != nil }
let beforeSwitch = AXBridge.rounds
apps.activate(3001, "com.google.Chrome", bundle("/Applications/Google Chrome.app"))
advance(1)
waitFor("A troca de app respeitou a opção desligada") {
    AXBridge.rounds == beforeSwitch && LabelPanel.suggestion == nil && LabelPanel.card == nil
}
coach.stop()
note("Fluxo verificado sem acessar janelas reais.")
