import Charts
import SwiftUI

// Les cartes qui se montrent de plusieurs façons : mêmes choix et mêmes mots que Moni-vie sur l'iPhone (Visuels.swift).
// Chaque appareil garde le sien : un grand écran et un téléphone ne se lisent pas pareil.

enum CarteVisuelle: String, CaseIterable, Identifiable {
    case bilans, activite, sommeil, signes, tendances
    var id: String { rawValue }
    var nom: String { switch self { case .bilans: "Où vous en êtes"; case .activite: "Activité"; case .sommeil: "Sommeil"; case .signes: "Votre dernière nuit"; case .tendances: "Tendances" } }
    /// Le premier est celui d'origine.
    var choix: [(id: String, nom: String, symbole: String)] {
        switch self {
        case .bilans: [("jauges", "Jauges", "gauge.medium"), ("barres", "Barres", "chart.bar.fill"), ("mots", "Mots", "text.alignleft")]
        case .activite: [("anneaux", "Anneaux", "circle.circle"), ("barres", "Barres", "chart.bar.fill"), ("chiffres", "Chiffres", "textformat.123")]
        case .sommeil: [("phases", "Déroulé de la nuit", "chart.bar.doc.horizontal"), ("anneau", "Anneau", "circle.dashed"), ("bande", "Bande", "rectangle.split.3x1"), ("chiffres", "Chiffres", "textformat.123")]
        case .signes: [("regles", "Réglettes", "slider.horizontal.3"), ("colonnes", "Colonnes", "chart.bar.xaxis"), ("tuiles", "Tuiles", "square.grid.2x2"), ("bref", "En bref", "text.alignleft")]
        case .tendances: [("cartes", "Cartes", "rectangle.grid.1x2"), ("liste", "Liste", "list.bullet")]
        }
    }
}

@MainActor @Observable
final class Visuels {
    static let ici = Visuels()
    private var l: [String: String] = {
        #if DEBUG
        // ENTREPOT_VISUELS="bilans=barres,sommeil=anneau" : pour les captures, sans rien enregistrer
        if let e = Essai.lit("VISUELS") { return Dictionary(e.split(separator: ",").compactMap { let p = $0.split(separator: "=").map(String.init); return p.count == 2 ? (p[0], p[1]) : nil }) { $1 } }
        #endif
        return UserDefaults.standard.dictionary(forKey: "visuels") as? [String: String] ?? [:]
    }()
    func de(_ c: CarteVisuelle) -> String { l[c.rawValue].flatMap { x in c.choix.first { $0.id == x }?.id } ?? c.choix[0].id }
    func met(_ c: CarteVisuelle, _ v: String) {
        l[c.rawValue] = v
        #if DEBUG
        if Essai.lit("VISUELS") != nil { return }
        #endif
        UserDefaults.standard.set(l, forKey: "visuels")
    }
    var dOrigine: Bool { CarteVisuelle.allCases.allSatisfy { de($0) == $0.choix[0].id } }
    func remet() { l = [:]; UserDefaults.standard.removeObject(forKey: "visuels") }
}

struct ChoixVisuel: View {
    let c: CarteVisuelle
    var titre = "Affichage"
    var body: some View {
        Picker(titre, selection: Binding(get: { Visuels.ici.de(c) }, set: { v in withAnimation(.snappy) { Visuels.ici.met(c, v) } })) { ForEach(c.choix, id: \.id) { Label($0.nom, systemImage: $0.symbole).tag($0.id) } }
    }
}

/// Le même bouton sur toutes les cartes qui ont un choix.
struct Pinceau: View {
    let c: CarteVisuelle
    var body: some View {
        Menu { ChoixVisuel(c: c).pickerStyle(.inline).labelsHidden() } label: { Image(systemName: "paintbrush").font(.body.weight(.medium)).frame(width: 28, height: 26).contentShape(Rectangle()) }
            .menuStyle(.button).buttonStyle(.borderless).menuIndicator(.hidden).fixedSize().help("Changer l'affichage : \(c.nom)").accessibilityLabel("Changer l'affichage de \(c.nom)")
    }
}

extension View {
    /// Pose le pinceau en haut à droite d'une carte créée avec `regle: true`. Il est au-dessus du bouton de la carte, pas dedans : sinon le clic ouvrirait la page.
    func pinceau(_ c: CarteVisuelle) -> some View { overlay(alignment: .topTrailing) { Pinceau(c: c).padding(.top, 13).padding(.trailing, 10) }.contextMenu { ChoixVisuel(c: c).pickerStyle(.inline) } }
}

/// Titre d'un groupe, avec le choix du visuel à côté.
struct TitreVisuel: View {
    let titre: String
    let c: CarteVisuelle
    var body: some View { HStack(alignment: .lastTextBaseline, spacing: 6) { TitreGroupe(titre); Pinceau(c: c) } }
}

// ---------- Où vous en êtes ----------

/// Les trois scores de la page Aujourd'hui.
struct BilansEnBref: View {
    let l: [Bilan]
    let ouvre: () -> Void
    private func nom(_ b: Bilan) -> String { b.id == "charge" ? "Entraînement" : b.nom }
    var body: some View {
        let v = Visuels.ici.de(.bilans)
        if v == "jauges" { Grille(mini: 250) { ForEach(l) { b in Button(action: ouvre) { TuileBilan(b: b) }.buttonStyle(.carte) } } }
        else {
            Button(action: ouvre) {
                Carte {
                    VStack(spacing: v == "barres" ? 14 : 10) { ForEach(l) { b in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Image(systemName: v == "barres" ? b.symbole : b.signe).foregroundStyle((v == "barres" ? b.couleur : b.teinte).vif).frame(width: 20)
                                Text(nom(b)).fontWeight(.medium)
                                if v == "mots" { Text(b.d.conseil.t).foregroundStyle(.secondary).lineLimit(1) }
                                Spacer(minLength: 10)
                                if v == "barres" { Text(b.chiffre).foregroundStyle(.secondary).monospacedDigit() }
                                MotVerre(mot: b.d.mot.t, couleur: b.teinte).fontWeight(.semibold)
                            }
                            if v == "barres" { BarreVerre(part: b.part, couleur: b.teinte) }
                        }.accessibilityElement(children: .combine)
                    } }
                }.contentShape(Rectangle())
            }.buttonStyle(.carte)
        }
    }
}

extension Bilan {
    /// De 0 à 1 ; la charge va jusqu'à deux fois l'habitude.
    var part: Double { (d.score.d ?? 0) / (id == "charge" ? 200 : 100) }
    var chiffre: String { d.score.d.map { id == "charge" ? "× \(nombre($0 / 100, 1))" : "\(nombre($0)) sur 100" } ?? "–" }
}

// ---------- Votre dernière nuit ----------

func motSigne(_ x: J) -> String { x.etat.i == 0 ? "comme d'habitude" : x.etat.i > 0 ? "plus haut" : "plus bas" }

/// Chaque signe dans sa colonne : la bande du milieu est l'habitude, le point est cette nuit.
struct SignesColonnes: View {
    let l: [J]
    let ouvre: (String) -> Void
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Array(l.enumerated()), id: \.offset) { _, x in
                let f = Famille.de(x.famille.t), c = x.etat.i == 0 ? f.couleur : Teinte.attention
                Button { ouvre(x.cle.t) } label: {
                    VStack(spacing: 7) {
                        GeometryReader { g in
                            let h = g.size.height
                            ZStack {
                                Capsule().fill(Teinte.piste).frame(width: 7)
                                RoundedRectangle(cornerRadius: 9).fill(f.couleur.vif.opacity(0.24)).frame(width: min(64, g.size.width), height: h / 2)
                                PointVerre(couleur: c, taille: 20).offset(y: -(h - 18) * x.position.n / 4)
                            }.frame(maxWidth: .infinity, maxHeight: .infinity)
                        }.frame(height: 150)
                        Text(x.texte.t).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(x.etat.i == 0 ? Color.primary : Teinte.attention)
                        Text(x.court.t).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).lineLimit(2)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).help("D'habitude : \(x.fourchette.t)").accessibilityElement(children: .ignore).accessibilityLabel("\(x.nom.t) : \(x.texte.t), \(motSigne(x))").accessibilityAddTraits(.isButton)
            }
        }
    }
}

struct SignesTuiles: View {
    let l: [J]
    let ouvre: (String) -> Void
    var body: some View {
        GrilleEgale(n: l.count, mini: 150) { ForEach(Array(l.enumerated()), id: \.offset) { _, x in
            let f = Famille.de(x.famille.t)
            Button { ouvre(x.cle.t) } label: {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) { Image(systemName: f.symbole).imageScale(.small); Text(x.court.t).lineLimit(1).minimumScaleFactor(0.75) }.font(.callout.weight(.semibold)).foregroundStyle(f.couleur)
                    Text(x.texte.t).font(.chiffre).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    Label(motSigne(x), systemImage: x.etat.i == 0 ? "equal" : x.etat.i > 0 ? "arrow.up" : "arrow.down").font(.caption).foregroundStyle(x.etat.i == 0 ? Color.secondary : Teinte.attention)
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(f.couleur.vif.opacity(0.12), in: .rect(cornerRadius: 14, style: .continuous)).contentShape(Rectangle())
            }.buttonStyle(.plain).help("D'habitude : \(x.fourchette.t)").accessibilityElement(children: .combine)
        } }
    }
}

struct SignesBref: View {
    let l: [J]
    let ouvre: (String) -> Void
    var body: some View {
        VStack(spacing: 9) { ForEach(Array(l.enumerated()), id: \.offset) { _, x in
            Button { ouvre(x.cle.t) } label: {
                HStack(spacing: 8) {
                    Image(systemName: x.etat.i == 0 ? "checkmark.circle.fill" : x.etat.i > 0 ? "arrow.up.circle.fill" : "arrow.down.circle.fill").foregroundStyle((x.etat.i == 0 ? Teinte.bien : Teinte.attention).vif)
                    Text(x.court.t); Text(motSigne(x)).foregroundStyle(.secondary); Spacer(minLength: 8); Text(x.texte.t).fontWeight(.semibold).monospacedDigit()
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityElement(children: .combine)
        } }
    }
}

// ---------- Sommeil ----------

/// Minutes de chaque phase, dans l'ordre du sommeil.
func phases(_ b: [BoutNuit]) -> [(phase: Phase, minutes: Double)] {
    [Phase.profond, .paradoxal, .leger, .endormi, .eveil].compactMap { p in let t = b.filter { $0.phase == p }.reduce(0) { $0 + $1.minutes }; return t > 0 ? (p, t) : nil }
}

struct NuitAnneau: View {
    let b: [BoutNuit]
    var body: some View {
        let l = phases(b), dort = l.filter { $0.phase != .eveil }.reduce(0) { $0 + $1.minutes }
        HStack(spacing: 22) {
            Chart(l, id: \.phase) { SectorMark(angle: .value("Minutes", $0.minutes), innerRadius: .ratio(0.72), angularInset: 1.5).foregroundStyle($0.phase.couleur.gradient).cornerRadius(3) }
                .frame(width: 124, height: 124).overlay { Text(duree(minutes: dort)).font(.system(size: 19, weight: .semibold, design: .rounded)) }.accessibilityHidden(true)
            LegendePhases(l: l)
        }
    }
}

struct LegendePhases: View {
    let l: [(phase: Phase, minutes: Double)]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { ForEach(l, id: \.phase) { x in
            HStack(spacing: 7) { Circle().fill(x.phase.couleur.relief).frame(width: 9, height: 9); Text(x.phase.nom).foregroundStyle(.secondary); Spacer(minLength: 6); Text(duree(minutes: x.minutes)).fontWeight(.medium).monospacedDigit() }.accessibilityElement(children: .combine)
        } }
    }
}

struct NuitBande: View {
    let b: [BoutNuit]
    var body: some View {
        let l = phases(b), total = max(1, l.reduce(0) { $0 + $1.minutes })
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { g in HStack(spacing: 2) { ForEach(l, id: \.phase) { x in RoundedRectangle(cornerRadius: 5).fill(x.phase.couleur.gradient).frame(width: max(3, (g.size.width - 2 * Double(l.count - 1)) * x.minutes / total)) } } }.frame(height: 28).accessibilityHidden(true)
            LegendePhases(l: l)
        }
    }
}

struct NuitChiffres: View {
    let b: [BoutNuit]
    var body: some View { Grille(mini: 92) { ForEach(phases(b), id: \.phase) { x in VStack(alignment: .leading, spacing: 1) { Text(duree(minutes: x.minutes)).font(.chiffre).monospacedDigit(); HStack(spacing: 5) { Circle().fill(x.phase.couleur.relief).frame(width: 8, height: 8); Text(x.phase.nom).font(.callout).foregroundStyle(.secondary) } }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine) } } }
}

// ---------- Tendances ----------

struct ListeTendances: View {
    let l: [J]
    let ouvre: (String) -> Void
    var body: some View {
        Carte { VStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.offset) { i, x in
            if i > 0 { Divider().padding(.leading, 34) }
            let f = Famille.de(x.famille.t)
            Button { ouvre(x.cle.t) } label: {
                HStack(spacing: 8) {
                    Image(systemName: f.symbole).foregroundStyle(f.couleur.vif).frame(width: 26)
                    Text(x.nom.t).fontWeight(.medium)
                    Spacer(minLength: 8)
                    Text("\(x.recentTexte.t), contre \(x.avantTexte.t)").foregroundStyle(.secondary).monospacedDigit()
                    Evolution(v: x.evolution.n, sens: x.bien.nul ? 0 : x.bien.b == x.hausse.b ? 1 : -1).frame(width: 64, alignment: .trailing)
                }.padding(.vertical, 8).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityElement(children: .combine)
        } } }
    }
}

// ---------- Réglages ----------

/// Tous les choix au même endroit, et le retour à l'affichage d'origine.
struct ReglagesAffichage: View {
    var body: some View {
        Form {
            Section { ForEach(CarteVisuelle.allCases) { ChoixVisuel(c: $0, titre: $0.nom).pickerStyle(.menu) } } footer: { Text("Le pinceau en haut d'une carte change la même chose. Ces choix restent sur ce Mac : l'iPhone garde les siens.").font(.caption).foregroundStyle(.secondary) }
            Button("Remettre comme à l'origine") { withAnimation { Visuels.ici.remet() } }.disabled(Visuels.ici.dOrigine)
        }.formStyle(.grouped)
    }
}
