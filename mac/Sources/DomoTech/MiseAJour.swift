import AppKit
import SwiftUI

/// Mise à jour : une seule petite fenêtre, ouverte de partout (menu DomoTech, barre des menus, Réglages, Résumé). Elle cherche,
/// répond, et installe : jamais besoin d'aller voir une autre page.
@MainActor @Observable
final class MiseAJour {
    static let ici = MiseAJour()
    enum Etat { case cherche, aJour, disponible(J), installe(J), erreur(String, J?) }
    private(set) var etat = Etat.cherche
    private var fenetre: NSWindow?

    /// `connue` : version déjà trouvée par la recherche quotidienne, montrée sans rien redemander.
    func ouvre(connue: J? = nil) {
        if fenetre == nil {
            let h = NSHostingController(rootView: VueMaj().environment(\.locale, Locale(identifier: "fr_FR")))
            h.sizingOptions = .preferredContentSize
            let f = NSWindow(contentViewController: h)
            f.styleMask = [.titled, .closable, .fullSizeContentView]
            f.title = "Mise à jour de DomoTech"
            f.titleVisibility = .hidden
            f.titlebarAppearsTransparent = true
            f.isReleasedWhenClosed = false
            f.center()
            fenetre = f
        }
        NSApp.activate()
        fenetre?.makeKeyAndOrderFront(nil)
        if case .installe = etat { return }
        if let connue { etat = .disponible(connue) } else { cherche() }
    }
    func ferme() { fenetre?.close() }

    func cherche() {
        etat = .cherche
        Task {
            do { let r = try await Moteur.appel("maj.cherche"); etat = r.nul ? .aJour : .disponible(r) } catch { etat = .erreur(error.localizedDescription, nil) }
        }
    }

    /// L'appli se remplace et se relance : on ne revient ici qu'en cas d'échec.
    func installe(_ v: J) {
        etat = .installe(v)
        Task {
            do { _ = try await Moteur.appel("maj.installe") } catch { etat = .erreur(error.localizedDescription, v) }
            Modele.ici.avanceMaj = nil
        }
    }
    #if DEBUG
    var numero: Int { fenetre?.windowNumber ?? 0 }
    #endif
}

private struct VueMaj: View {
    @Bindable var maj = MiseAJour.ici
    @Bindable var m = Modele.ici

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72).accessibilityHidden(true)
            contenu
        }
        .multilineTextAlignment(.center).padding(.horizontal, 28).padding(.bottom, 24).padding(.top, 8).frame(width: 400)
    }

    @ViewBuilder private var contenu: some View {
        switch maj.etat {
        case .cherche:
            titre("Recherche d'une mise à jour…", nil)
            ProgressView().controlSize(.small)
        case .aJour:
            titre("DomoTech est à jour", "Vous avez la dernière version (\(m.etat.version.t)).")
            Button("OK") { maj.ferme() }.keyboardShortcut(.defaultAction).controlSize(.large)
        case .disponible(let v):
            titre("DomoTech \(v.version.t) est disponible", "Vous avez la version \(m.etat.version.t). L'appli se remplace et se rouvre toute seule, vos données sont gardées.")
            if !v.notes.t.isEmpty { Nouveautes(texte: v.notes.t) }
            HStack(spacing: 10) {
                Button("Plus tard") { maj.ferme() }.keyboardShortcut(.cancelAction)
                Button("Installer") { maj.installe(v) }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }.controlSize(.large)
        case .installe(let v):
            titre("Installation de DomoTech \(v.version.t)", "L'appli va se rouvrir toute seule.")
            ProgressView(value: m.avanceMaj).progressViewStyle(.linear)
        case .erreur(let t, let v):
            titre(v == nil ? "Recherche impossible" : "Installation impossible", t)
            HStack(spacing: 10) {
                Button("Fermer") { maj.ferme() }.keyboardShortcut(.cancelAction)
                Button("Réessayer") { if let v { maj.installe(v) } else { maj.cherche() } }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }.controlSize(.large)
        }
    }

    private func titre(_ t: String, _ d: String?) -> some View {
        VStack(spacing: 6) {
            Text(t).font(.title3.bold())
            if let d { Text(d).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

/// Notes de version : gras et listes « - », le reste tel quel.
private struct Nouveautes: View {
    let texte: String
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                ForEach(Array(texte.split(separator: "\n").enumerated()), id: \.offset) { _, l in
                    let puce = l.hasPrefix("- ")
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if puce { Text("•").foregroundStyle(.secondary) }
                        Text((try? AttributedString(markdown: String(puce ? l.dropFirst(2) : l))) ?? AttributedString(String(l))).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }.font(.callout).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
        .frame(height: 190).background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
    }
}
