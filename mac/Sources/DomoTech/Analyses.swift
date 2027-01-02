import Charts
import SwiftUI

/// Onglet Analyses : où j'en suis, ce qui a changé, et les liens entre mes habitudes et mes mesures (calculs : moteur, `analyse.rs`).
struct Analyses: View {
    @Bindable var m = Modele.ici
    @State private var r = J()

    var body: some View {
        Group {
            if r.nul && m.etat.sante.ouvert.b { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
            else if m.etat.sante.vide.b || r.nul { SansSante(quoi: "vos analyses") }
            else { page }
        }
        .navigationTitle("Analyses")
        .task(id: "\(m.vSante) \(m.etat.sources.nutrifood.date.n)") { if let x = await Moteur.page("analyse") { r = x.nul ? J([String: Any]()) : x } }
    }

    private var page: some View {
        Defile {
            Fraicheur()
            let bilans = Bilan.lit(r)
            if bilans.isEmpty && r.energie.nul {
                Carte(titre: "Encore un peu de patience", symbole: "hourglass", couleur: .secondary) {
                    Text("DomoTech vous compare à votre propre habitude. Il lui faut environ deux semaines de sommeil et de fréquence cardiaque, et un mois de séances pour la charge d'entraînement.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                TitreVisuel(titre: "Où vous en êtes", c: .bilans)
                Grille(mini: 290) { ForEach(bilans) { CarteBilan(b: $0) } }
                if !r.charge.serie.l.isEmpty { CarteCharge(c: r.charge) }
                if !r.energie.nul { CarteEnergie(e: r.energie) }
            }
            if !r.conseils.rien.b { ConseilsMesures(c: r.conseils) }
            TitreGroupe("Cette semaine")
            CarteFaits(l: r.faits.l)
            let neutres = r.liens.l.filter { $0.bien.nul }
            if !neutres.isEmpty {
                TitreGroupe("Vos habitudes et vos mesures")
                Text("Des liens observés dans vos données des neuf derniers mois. Ils montrent ce qui va ensemble, pas forcément ce qui cause quoi.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Grille(mini: 380) { ForEach(neutres, id: \.titre.t) { CarteLien(l: $0) } }
            }
            Button { m.page = .bienetre } label: { Carte { Label("Ce qui vous réussit et ce qui vous pèse : dans Bien-être", systemImage: "face.smiling") }.contentShape(Rectangle()) }.buttonStyle(.carte)
            if !r.habitudes.l.isEmpty {
                TitreGroupe("Votre semaine type")
                Grille(mini: 300) { ForEach(r.habitudes.l, id: \.cle.t) { CarteSemaine(h: $0) } }
            }
            Text("Calculé sur ce Mac, à partir de vos seules données. Ces repères aident à suivre des habitudes ; ils ne remplacent pas un avis médical.").font(.caption).foregroundStyle(.secondary).padding(.top, 6)
        }
    }
}

/// Un score, comparé à l'habitude de la personne.
struct Bilan: Identifiable {
    let id, nom, symbole: String
    let couleur: Color
    let d: J
    static func lit(_ r: J) -> [Bilan] {
        [Bilan(id: "recuperation", nom: "Récupération", symbole: "bolt.heart.fill", couleur: Famille.de("coeur").couleur, d: r.recuperation),
         Bilan(id: "sommeil", nom: "Sommeil", symbole: "bed.double.fill", couleur: Famille.de("sommeil").couleur, d: r.sommeil),
         Bilan(id: "charge", nom: "Charge d'entraînement", symbole: "figure.run", couleur: Teinte.page(.sport), d: r.charge)].filter { !$0.d.nul }
    }
    var aide: String {
        switch id {
        case "recuperation": "Votre corps est-il reposé ? DomoTech compare la variabilité de votre cœur, votre pouls au repos, votre sommeil, votre respiration et votre température à vos 60 derniers jours. 60 est votre journée ordinaire ; au-dessus, vous êtes mieux que d'habitude. « + » veut dire que le signe joue en votre faveur, « − » l'inverse."
        case "sommeil": "Une note sur vos 7 dernières nuits : surtout la durée, puis la régularité de l'heure du coucher et la part du temps au lit passée à dormir. « Manque sur 7 nuits » additionne ce qui manque pour atteindre 7 heures chaque nuit."
        default: "Tout l'effort de vos séances des 7 derniers jours, comparé à une semaine habituelle (la moyenne de vos 4 dernières). « × 1 » : comme d'habitude. « × 2 » : deux fois plus. Une séance longue ou à pouls élevé compte davantage. Entre × 0,8 et × 1,3, votre corps est dans ses habitudes."
        }
    }
    var teinte: Color { [Teinte.mal, Teinte.attention, Teinte.bien][max(0, min(2, d.teinte.i))] }
    var signe: String { ["exclamationmark.triangle.fill", "minus.circle.fill", "checkmark.circle.fill"][max(0, min(2, d.teinte.i))] }
}

/// Anneau d'un score sur 100 ; la charge est un nombre de fois l'habitude (« × 1 » au milieu).
struct Jauge: View {
    let b: Bilan
    var taille: CGFloat = 84
    var body: some View {
        let v = b.d.score.d
        let part = (v ?? 0) / (b.id == "charge" ? 200 : 100)
        ZStack {
            // Le cœur du cadran : un disque de verre, à peine teinté
            Circle().fill(RadialGradient(colors: [b.teinte.vif.opacity(0.02), b.teinte.vif.opacity(0.16)], center: .init(x: 0.5, y: 0.3), startRadius: 0, endRadius: taille * 0.4)).overlay { Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.8), .white.opacity(0.1)], startPoint: .top, endPoint: .bottom), lineWidth: 1) }.padding(taille * 0.11)
            ArcVerre(part: v == nil ? nil : part, couleur: b.teinte, trait: taille / 7.5, tour: 0.75, depart: 135)
            Text(v.map { b.id == "charge" ? "× \(nombre($0 / 100, 1))" : nombre($0) } ?? "–").font(.system(size: taille * (b.id == "charge" ? 0.26 : 0.33), weight: .semibold, design: .rounded)).monospacedDigit()
        }.frame(width: taille, height: taille).padding(taille / 18).accessibilityHidden(true)
    }
}

struct CarteBilan: View {
    let b: Bilan
    var body: some View {
        Carte(titre: b.nom, symbole: b.symbole, couleur: b.couleur, aide: b.aide) {
            let v = Visuels.ici.de(.bilans)
            HStack(spacing: 16) {
                if v == "jauges" { Jauge(b: b) }
                VStack(alignment: .leading, spacing: 4) {
                    Label { Text(b.d.mot.t) } icon: { Image(systemName: b.signe).foregroundStyle(b.teinte.vif) }.font(.title3.weight(.semibold))
                    Text(b.d.conseil.t).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            if v == "barres" { VStack(alignment: .trailing, spacing: 4) { Text(b.chiffre).font(.callout.weight(.medium)).monospacedDigit(); BarreVerre(part: b.part, couleur: b.teinte) } }
            Divider()
            VStack(spacing: 7) {
                ForEach(b.d.facteurs.l, id: \.nom.t) { f in
                    HStack(spacing: 7) {
                        Image(systemName: f.effet.i > 0 ? "plus.circle.fill" : f.effet.i < 0 ? "minus.circle.fill" : "circle.fill").foregroundStyle(f.effet.i > 0 ? Teinte.bien : f.effet.i < 0 ? Teinte.mal : Color.secondary.opacity(0.4)).imageScale(.small)
                            .help(f.effet.i > 0 ? "Joue en votre faveur" : f.effet.i < 0 ? "Joue en votre défaveur" : "Comme d'habitude")
                        Text(f.nom.t).foregroundStyle(.secondary).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(f.texte.t).fontWeight(.medium).monospacedDigit()
                        if let h = f.habitude.s { Text("hab. \(h)").font(.caption).foregroundStyle(.secondary).monospacedDigit() }
                    }.font(.callout).lineLimit(1)
                }
            }
        }
    }
}

/// Charge des 7 derniers jours contre la semaine habituelle, sur 3 mois.
struct CarteCharge: View {
    let c: J
    @State private var vu: Date?
    @State private var ouvert = false
    private func seance(_ s: J) -> some View {
        let d = s["doublons"].textes
        return HStack(spacing: 10) {
            Image(systemName: SportUI.symbole(s.sport.t)).foregroundStyle(Teinte.page(.sport).vif).frame(width: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(s.nom.t).fontWeight(.medium)
                Text([s.debut.dt.map { "\(Jour.court($0)) à \(Jour.ecrit($0, "HH:mm"))".maj }, s.source.t.isEmpty ? nil : s.source.t, d.isEmpty ? nil : "aussi dans \(d.joined(separator: ", ")), compté une fois", s.fcMoy.d == nil ? "sans pouls : effort estimé" : "pouls moyen \(nombre(s.fcMoy.n))"].compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Text(s.duree.t).foregroundStyle(.secondary)
            Text("\(nombre(s.points.n)) points").fontWeight(.medium).frame(width: 82, alignment: .trailing)
        }.font(.callout).monospacedDigit().padding(.vertical, 6)
    }
    var body: some View {
        let l = c.serie.l
        let survole = vu.flatMap { v in l.first { $0.date.dt.map { Jour.cal.isDate($0, inSameDayAs: v) } ?? false } }
        Carte(titre: "Votre effort sur 3 mois", symbole: "chart.line.uptrend.xyaxis", couleur: Teinte.page(.sport), aide: "La ligne est l'effort de vos 7 derniers jours, en points : plus la séance est longue et le pouls haut, plus elle rapporte. La bande grise est ce à quoi votre corps est habitué. Au-dessus, vous en faites plus que d'habitude ; en dessous, moins.") {
            Chart {
                ForEach(Array(l.enumerated()), id: \.offset) { _, x in
                    AreaMark(x: .value("Jour", x.date.dt ?? .now), yStart: .value("Bas", x.habitude.n * 0.8), yEnd: .value("Haut", x.habitude.n * 1.3)).foregroundStyle(by: .value("Série", "Votre habitude"))
                }
                ForEach(Array(l.enumerated()), id: \.offset) { _, x in
                    LineMark(x: .value("Jour", x.date.dt ?? .now), y: .value("Charge", x.semaine.n)).foregroundStyle(by: .value("Série", "7 derniers jours")).lineStyle(StrokeStyle(lineWidth: 2)).interpolationMethod(.monotone)
                }
                if let s = survole {
                    RuleMark(x: .value("Jour", s.date.dt ?? .now)).foregroundStyle(Color.secondary.opacity(0.4)).annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        Bulle(titre: Jour.ecrit(s.date.dt ?? .now, "EEEE d MMMM").maj, lignes: ["Ces 7 jours : \(nombre(s.semaine.n)) points", "Votre habitude : \(nombre(s.habitude.n * 0.8)) à \(nombre(s.habitude.n * 1.3))"])
                    }
                }
            }
            .chartForegroundStyleScale(["7 derniers jours": Teinte.page(.sport).vif, "Votre habitude": Color.secondary.opacity(0.18)])
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine().foregroundStyle(Teinte.trait); AxisValueLabel() } }
            .chartXAxis { AxisMarks(values: .stride(by: .month)) { AxisGridLine().foregroundStyle(Teinte.trait); AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
            .modifier(Survol(date: $vu)).frame(height: 180)
            if !c.detail.l.isEmpty {
                DisclosureGroup("Séances comptées ces 7 jours (\(c.detail.l.count))", isExpanded: $ouvert) {
                    VStack(spacing: 0) { ForEach(Array(c.detail.l.enumerated()), id: \.offset) { i, s in if i > 0 { Divider() }; seance(s) } }.padding(.top, 6)
                    Text("Une séance vous semble fausse ? Corrigez-la ou supprimez-la dans l'app Forme ou Santé de l'iPhone, puis envoyez de nouveau. La même séance notée par plusieurs applis ne compte qu'une fois.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                }
                #if DEBUG
                .onAppear { if Essai.lit("DETAIL") != nil { ouvert = true } }
                #endif
            }
        }
    }
}

struct CarteEnergie: View {
    let e: J
    private func signe(_ v: Double, _ d: Int = 0) -> String { (v > 0 ? "+" : v < 0 ? "−" : "") + nombre(abs(v), d) }
    var body: some View {
        Carte(titre: "Énergie et poids", symbole: "flame.fill", couleur: Teinte.page(.repas), note: "4 dernières semaines") {
            Grille(mini: 140) {
                if let a = e.apports.d { Chiffre(nom: "Mangé par jour", valeur: nombre(a), unite: "kcal") }
                if let d = e.depenses.d { Chiffre(nom: "Dépensé par jour", valeur: nombre(d), unite: "kcal") }
                if let s = e.solde.d { Chiffre(nom: "Solde", valeur: signe(s), unite: "kcal/jour") }
                if let p = e.poidsSemaine.d { Chiffre(nom: "Poids", valeur: signe(p, 2), unite: "kg/semaine") }
                if let p = e.proteinesKg.d { Chiffre(nom: "Protéines", valeur: nombre(p, 1), unite: "g/kg") }
            }
            if let t = e.texte.s { Text(t).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            else { Text("Notez vos repas au moins 7 jours, dans NutriFood ou dans une appli reliée à Santé, pour comparer ce que vous mangez à ce que vous dépensez.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

struct Chiffre: View {
    let nom, valeur: String
    var unite = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(nom).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 4) { Text(valeur).font(.chiffre).monospacedDigit(); Text(unite).font(.callout).foregroundStyle(.secondary) }.lineLimit(1).minimumScaleFactor(0.7)
        }.accessibilityElement(children: .combine)
    }
}

/// Ce qui sort de l'ordinaire cette semaine ; un clic ouvre la mesure.
struct CarteFaits: View {
    let l: [J]
    var max = 6
    var body: some View {
        Carte {
            if l.isEmpty { Label("Rien d'inhabituel : cette semaine ressemble aux précédentes.", systemImage: "checkmark.circle").foregroundStyle(.secondary) }
            VStack(spacing: 0) {
                ForEach(Array(l.prefix(max).enumerated()), id: \.offset) { i, f in
                    let fam = Famille.de(f.famille.t)
                    if i > 0 { Divider().padding(.leading, 42) }
                    Button { Modele.ici.mesureVoulue = f.cle.t; Modele.ici.page = .sante } label: {
                        HStack(spacing: 12) {
                            Image(systemName: fam.symbole).billeVerre(fam.couleur, 30)
                            VStack(alignment: .leading, spacing: 1) { Text(f.nom.t).fontWeight(.medium); Text(f.texte.t).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                            Spacer(minLength: 8)
                            Evolution(v: f.evolution.d ?? 0, sens: f.bien.nul ? 0 : f.bien.b == f.hausse.b ? 1 : -1)
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary).imageScale(.small)
                        }.padding(.vertical, 9).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}

struct CarteLien: View {
    let l: J
    @State private var ouvert = false
    var body: some View {
        let f = Famille.de(l.famille.t)
        Carte {
            Label { Text(l.titre.t).font(.headline).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: f.symbole).foregroundStyle(f.couleur.vif) }
            Text(l.texte.t).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                let force = abs(l.force.n)
                HStack(spacing: 2) { ForEach(0..<3, id: \.self) { i in Capsule().fill(i < (force >= 0.45 ? 3 : force >= 0.28 ? 2 : 1) ? f.couleur.vif : Teinte.piste).frame(width: 14, height: 5) } }.accessibilityHidden(true)
                Text(force >= 0.45 ? "Lien fort" : force >= 0.28 ? "Lien net" : "Lien léger")
                Text("· \(l.jours.i) jours comparés")
                Spacer(minLength: 8)
                Button(ouvert ? "Masquer" : "Voir les jours") { withAnimation(.snappy) { ouvert.toggle() } }.buttonStyle(.link)
            }.font(.caption).foregroundStyle(.secondary)
            if ouvert {
                let p = l.points.l
                Chart(Array(p.enumerated()), id: \.offset) { _, x in
                    PointMark(x: .value(l.nomA.t, x[0].n), y: .value(l.nomB.t, x[1].n)).foregroundStyle(f.couleur.opacity(0.45)).symbolSize(28)
                }
                .chartXScale(domain: .automatic(includesZero: false)).chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) { v in AxisGridLine().foregroundStyle(Teinte.trait); AxisValueLabel { if let d = v.as(Double.self) { Text(etiquette(d)) } } } }
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine().foregroundStyle(Teinte.trait); AxisValueLabel() } }
                .chartXAxisLabel(l.nomA.t).chartYAxisLabel(l.nomB.t).frame(height: 200)
            }
        }
    }
    private func etiquette(_ d: Double) -> String {
        guard ["coucher", "diner"].contains(l.a.t) else { return nombre(d, d.rounded() == d ? 0 : 1) }
        let t = ((Int(d) % 1440) + 1440) % 1440
        return "\(t / 60) h \(String(format: "%02d", t % 60))"
    }
}

struct CarteSemaine: View {
    let h: J
    @State private var vu: String?
    private static let jours = ["lun.", "mar.", "mer.", "jeu.", "ven.", "sam.", "dim."]
    var body: some View {
        let f = Famille.de(h.famille.t), v = h.valeurs.l.map(\.n), haut = v.max() ?? 1
        Carte(titre: h.nom.t, symbole: f.symbole, couleur: f.couleur, note: "moyenne sur 12 semaines") {
            Chart(Array(v.enumerated()), id: \.offset) { i, x in
                BarMark(x: .value("Jour", Self.jours[i]), y: .value(h.nom.t, x), width: .ratio(0.62)).foregroundStyle(x == haut ? f.couleur.vif : f.couleur.vif.opacity(0.45)).cornerRadius(4)
                    .annotation(position: .top, spacing: 2) { if vu == Self.jours[i] { Text(h["textes"][i].t).font(.caption2.weight(.semibold)).fixedSize() } }
            }
            .chartXScale(domain: Self.jours).chartYScale(domain: 0...(haut * 1.15)).chartYAxis(.hidden).chartXSelection(value: $vu).frame(height: 120)
            .chartOverlay { p in GeometryReader { g in Rectangle().fill(.clear).contentShape(Rectangle()).onContinuousHover { e in if case .active(let o) = e, let q = p.plotFrame { vu = p.value(atX: o.x - g[q].origin.x) } else { vu = nil } } } }
            Text(h.texte.t).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
