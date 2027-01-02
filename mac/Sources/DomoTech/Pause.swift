import AppKit
import IOKit.pwr_mgt
import SwiftUI

/// Propose de se lever après un long moment devant le Mac. Seul le temps écoulé depuis le dernier geste est lu, jamais ce qui est tapé.
@MainActor @Observable
final class Pause {
    static let ici = Pause()
    private static let d = UserDefaults.standard

    var actif = d.object(forKey: "pause") as? Bool ?? true { didSet { Self.d.set(actif, forKey: "pause"); depuis = nil; regle() } }
    var minutes = d.object(forKey: "pauseMinutes") as? Int ?? 60 { didSet { Self.d.set(minutes, forKey: "pauseMinutes"); depuis = nil } }
    /// Début du moment passé devant l'écran ; une absence de cinq minutes le remet à zéro.
    private var depuis: Date?
    private var silence = Date.distantPast
    private var horloge: Timer?

    func regle() {
        horloge?.invalidate(); horloge = nil
        guard actif else { Rappels.fermePause(); return }
        let t = Timer(timeInterval: 60, repeats: true) { _ in MainActor.assumeIsolated { Pause.ici.regarde() } }
        // Une minute plus ou moins : macOS groupe ce réveil avec d'autres
        t.tolerance = 30
        RunLoop.main.add(t, forMode: .common)
        horloge = t
    }

    private func regarde() {
        let immobile = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        let heure = Jour.cal.component(.hour, from: Date())
        switch Self.decide(immobile: immobile, depuis: depuis, maintenant: Date(), minutes: minutes, heure: heure, silence: silence, occupe: { Self.appelOuFilm }) {
        case .absent: depuis = nil; Rappels.fermePause()
        case .compte(let d): depuis = d
        case .propose: silence = Date().addingTimeInterval(10 * 60); Rappels.pause(minutes)
        }
    }

    enum Choix: Equatable { case absent, compte(Date), propose }
    nonisolated static func decide(immobile: Double, depuis: Date?, maintenant: Date, minutes: Int, heure: Int, silence: Date, occupe: () -> Bool) -> Choix {
        if immobile >= 300 { return .absent }
        let d = depuis ?? maintenant.addingTimeInterval(-immobile)
        guard maintenant.timeIntervalSince(d) >= Double(minutes) * 60, (8..<22).contains(heure), maintenant >= silence, !occupe() else { return .compte(d) }
        return .propose
    }

    func fait() { depuis = nil }
    func plusTard() { silence = Date().addingTimeInterval(10 * 60) }
    func pasAujourdhui() { silence = Jour.plus(Jour.aujourdhui, 1) }

    /// Une appli garde l'écran allumé : appel vidéo, film ou présentation. Ce n'est pas le moment.
    private static var appelOuFilm: Bool {
        var etats: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsStatus(&etats) == kIOReturnSuccess, let e = etats?.takeRetainedValue() as? [String: Int] else { return false }
        return (e["PreventUserIdleDisplaySleep"] ?? 0) > 0
    }
}

struct VuePause: View {
    let minutes: Int
    let ferme: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "figure.walk").font(.title2).foregroundStyle(Teinte.bouge.vif).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Deux minutes debout ?").font(.headline)
                    Text("Vous êtes devant le Mac depuis plus \(minutes == 60 ? "d'une heure" : "de \(duree(minutes: Double(minutes)))"). Un verre d'eau, la fenêtre, quelques pas.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack {
                Button("J'y vais") { Pause.ici.fait(); ferme() }.buttonStyle(.borderedProminent)
                Button("Dans 10 min") { Pause.ici.plusTard(); ferme() }
                Button("Pas aujourd'hui") { Pause.ici.pasAujourdhui(); ferme() }
            }
        }
        .padding(14).frame(width: 360, alignment: .leading).background(.regularMaterial, in: .rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Teinte.trait) }
    }
}

struct CartePause: View {
    @Bindable var p = Pause.ici
    var body: some View {
        Carte(titre: "Petites pauses", symbole: "figure.walk.motion", couleur: Teinte.bouge, aide: "DomoTech regarde seulement depuis combien de temps le clavier et la souris n'ont pas bougé, jamais ce que vous tapez. Cinq minutes d'absence comptent comme une pause. Rien avant 8 h, après 22 h, ni pendant un appel vidéo ou un film.") {
            Toggle("Me proposer de me lever", isOn: $p.actif).toggleStyle(.switch)
            if p.actif { Picker("Après", selection: $p.minutes) { ForEach([30, 45, 60, 90, 120], id: \.self) { Text(duree(minutes: Double($0))).tag($0) } }.frame(maxWidth: 220) }
            Text("Une petite fenêtre en haut à droite, quand vous restez longtemps devant le Mac.").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
