import Foundation
import Testing
@testable import JARVIS

/// The sentences added in 1.30.92 (DirectCommand+Study.swift). Invented examples, at a fixed moment:
/// Tuesday 15 December 2026, 17:30.
@Suite("Frasi di studio, sveglia e file senza modello")
struct StudyPhrasesTests {
    static let now = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 17, minute: 30))!
    static func at(_ hour: Int, _ minute: Int = 0, day: Int = 15) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    @Test("Resoconto, con le parole dette") func report() {
        #expect(DirectCommand.parse("Nel resoconto scrivi ripasso derivate, integrali doppi") == .report(text: "ripasso derivate, integrali doppi", stopping: false))
        #expect(DirectCommand.parse("Ehi Al, interrompi lo studio di Geometria, nel resoconto scrivi continuare dalle matrici") == .report(text: "continuare dalle matrici", stopping: true))
        #expect(DirectCommand.parse("nel resoconto scrivi niente") != .report(text: "niente", stopping: false))
    }

    @Test("Sessione in corso", arguments: [
        ("Interrompi ed elimina la sessione in corso", DirectCommand.deleteCurrentSession),
        ("interrompi la sessione di geometria ed eliminala", .deleteCurrentSession),
        ("Ci ho ripensato, interrompi la sessione", .stopSession),
        ("interrompi la sessione di geometria", .stopSession),
        ("elimina la sessione di geometria", .deleteSession(name: "Geometria")),
        ("Ricomincio a studiare", .resumeSession),
        ("leggi le mail importanti", .mail),
        ("come va lo studio? cosa mi consigli di studiare adesso?", .studyPlan),
        ("come va lo studio di geometria?", .studyOf("Geometria")),
        ("che materie devo ancora dare per la mia laurea?", .booklet(.missing(year: nil))),
        ("Trova i PDF dei miei appunti di geometria", .findFiles(query: "appunti di geometria", kind: "pdf")),
        ("aggiungi geometria al piano di studio con un obiettivo di 8 ore a settimana", .studyGoal(subject: "Geometria", hours: 8)),
        ("voglio studiare geometria 5 ore a settimana", .studyGoal(subject: "Geometria", hours: 5)),
    ]) func sessions(said: String, meant: DirectCommand) {
        #expect(DirectCommand.parse(said) == meant)
    }

    @Test("Sessione iniziata prima") func startedEarlier() {
        func parse(_ s: String) -> DirectCommand? { DirectCommand.studyDetails(s, now: Self.now) }
        #expect(parse("ho iniziato a studiare geometria un'ora fa, avvia la sessione con il contatore ad un'ora") == .startEarlier(name: "Geometria", minutesAgo: 60))
        #expect(parse("ho iniziato a studiare mezz'ora fa chimica due aggiungi la sessione") == .startEarlier(name: "Chimica Due", minutesAgo: 30))
        #expect(parse("ho iniziato a studiare geometria alle 16 e 20") == .startEarlier(name: "Geometria", minutesAgo: 70))
        #expect(parse("ho iniziato a studiare geometria ieri") == nil)
    }

    @Test("Studio già fatto") func alreadyDone() {
        func parse(_ s: String) -> DirectCommand? { DirectCommand.studyDetails(s, now: Self.now) }
        #expect(parse("aggiungi mezz'ora di studio di geometria") == .logStudy(name: "Geometria", minutes: 30, end: nil))
        #expect(parse("registra due ore di studio di geometria") == .logStudy(name: "Geometria", minutes: 120, end: nil))
        #expect(parse("aggiungi mezz'ora di studio di geometria fatta oggi dalle 17:00 ad adesso") == .logStudy(name: "Geometria", minutes: 30, end: Self.now))
        #expect(parse("registra che ho iniziato una sessione di studio di geometria alle 11 e 20 finita alle 12 e 20") == .logStudy(name: "Geometria", minutes: 60, end: Self.at(12, 20)))
        #expect(parse("registra una sessione di geometria dalle 3 alle 5") == .logStudy(name: "Geometria", minutes: 120, end: Self.at(17)))
        #expect(parse("registra una sessione di geometria dalle 9 alle 11") == .logStudy(name: "Geometria", minutes: 120, end: Self.at(11)))
        #expect(parse("registra due ore di studio di geometria fatte ieri") == nil)      // another day: the model
        #expect(parse("aggiungi 10 minuti al timer") == nil)
    }

    @Test("Sveglia") func alarm() {
        func parse(_ s: String) -> DirectCommand? { DirectCommand.alarm(DirectCommand.clean(s), now: Self.now) }
        #expect(parse("mettimi una sveglia per le 7.20 di mattina") == .alarm(Self.at(7, 20, day: 16)))
        #expect(parse("metti una sveglia per le 7") == .alarm(Self.at(7, day: 16)))          // not 19:00
        #expect(parse("sveglia domani alle 8 e mezza") == .alarm(Self.at(8, 30, day: 16)))
        #expect(parse("metti una sveglia alle 20") == .alarm(Self.at(20)))
        #expect(parse("sveglia il robot alle 7") == nil)
        #expect(parse("togli la sveglia") == nil)
    }

    @Test("Restano al modello", arguments: ["riassumimi le notizie", "spiegami le notizie di oggi", "come va lo studio della pronuncia inglese secondo te rispetto a ieri",
                                              "trova su internet i pdf di geometria", "ho iniziato a studiare perché mi piace"]) func toTheModel(said: String) {
        #expect(DirectCommand.parse(said) == nil)
    }
}
