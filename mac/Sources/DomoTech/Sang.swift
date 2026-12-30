import Charts
import PDFKit
import SwiftUI

/// Prises de sang : la dernière, résultat par résultat, contre celle d'avant. Calculs dans le moteur (`sang/`).
struct Sang: View {
    @Bindable private var m = Modele.ici
    @Bindable private var d = DossierSang.ici
    @State private var r = J()
    @State private var date: String?
    @State private var avec: String?
    @State private var verifie: AVerifier?
    @State private var version = 0

    private struct AVerifier: Identifiable { let p: J; var id: String { p.id.t } }

    var body: some View {
        Group {
            if r.nul { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
            else if r.jours.l.isEmpty && r.attente.l.isEmpty && d.soucis.isEmpty { vide }
            else { page }
        }
        .navigationTitle("Prises de sang")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button(action: choisitDocuments) { Label("Ajouter", systemImage: "plus") }.help("Ajouter un compte rendu (PDF ou photo)")
                Menu {
                    Button("Ouvrir le dossier") { if let u = d.dossier { NSWorkspace.shared.open(u) } }
                    Button("Choisir un autre dossier…", action: choisitDossier)
                    if d.choisi { Button("Revenir au dossier de DomoTech") { Task { await d.choisit(nil) } } }
                    Divider()
                    Button("Relire les documents écartés") { Task { await d.relit(); if m.message == nil { m.message = "Aucun nouveau résultat trouvé dans le dossier." } } }
                } label: { Label("Dossier", systemImage: "folder") }.help(d.dossier?.path ?? "Dossier des comptes rendus")
            }
        }
        .task(id: "\(m.vSante) \(date ?? "") \(avec ?? "") \(version)") {
            var a: [String: Any] = [:]
            a["date"] = date; a["avec"] = avec
            do { r = try await Moteur.appel("sang", a) } catch { m.message = error.localizedDescription; r = J([String: Any]()) }
            #if DEBUG
            if Essai.lit("VERIFIE") != nil, let p = r.attente.l.first { verifie = AVerifier(p: p) }
            #endif
        }
        .task { await d.demarre() }
        .sheet(item: $verifie) { x in FicheVerification(p: x.p) { version += 1 } }
    }

    // ---------- Ajout ----------

    private func choisitDocuments() {
        let o = NSOpenPanel()
        o.allowsMultipleSelection = true
        o.allowedContentTypes = [.pdf, .image]
        o.message = "Choisissez des comptes rendus de laboratoire (PDF ou photos). Une copie est gardée dans le dossier « Prises de sang »."
        if o.runModal() == .OK { let l = o.urls; Task { await d.ajoute(l) } }
    }
    private func choisitDossier() {
        let o = NSOpenPanel()
        o.canChooseDirectories = true; o.canChooseFiles = false; o.canCreateDirectories = true
        o.message = "Choisissez le dossier où vous rangez vos prises de sang. DomoTech le lit sans rien y changer."
        if o.runModal() == .OK, let u = o.url { Task { await d.choisit(u) } }
    }

    private var vide: some View {
        Vide(symbole: "drop", titre: "Suivez vos prises de sang", texte: "Déposez ici les comptes rendus de votre laboratoire, en PDF ou en photo. DomoTech lit chaque résultat sur ce Mac et le compare à la fois d'avant. Tout nouveau document rangé dans le dossier « Prises de sang » est lu tout seul.") {
            Button("Choisir des documents…", action: choisitDocuments).buttonStyle(.borderedProminent)
            Button("Ouvrir le dossier") { if let u = d.dossier { NSWorkspace.shared.open(u) } }
            if d.enCours > 0 { ProgressView("Lecture… (une minute pour la première photo)").controlSize(.small) }
        }
    }

    // ---------- Page ----------

    private var page: some View {
        Defile {
            if d.enCours > 0 { HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Lecture des documents… La première photo peut prendre une minute.").foregroundStyle(.secondary) } }
            ForEach(r.attente.l, id: \.id.t) { p in
                Bandelette(symbole: "doc.text.magnifyingglass", titre: "À vérifier : \(p.date.dt.map { "prise de sang du \(Jour.ecrit($0, "d MMMM yyyy"))" } ?? p.fichier.t)", texte: "Ce compte rendu attend votre accord : \(p.motif.t).") { Button("Vérifier…") { verifie = AVerifier(p: p) }.buttonStyle(.borderedProminent) }
            }
            ForEach(d.soucis) { CarteSouci(s: $0) }
            if !r.jours.l.isEmpty {
                entete
                CarteBilanSang(r: r, date: r.date.t, avec: avec)
                let l = r.lignes.l
                let surveille = l.filter { $0.groupe.t == "surveille" }, mieux = l.filter { $0.groupe.t == "mieux" }, reste = l.filter { $0.groupe.t == "reste" }
                if !surveille.isEmpty { TitreGroupe("À surveiller"); tableau(surveille.filter { $0.sens.i < 0 } + surveille.filter { $0.sens.i >= 0 }) }
                if !r.conseils.l.isEmpty {
                    TitreGroupe("Que faire pour aller mieux ?")
                    ForEach(Array(r.conseils.l.enumerated()), id: \.element.titre.t) { i, c in CarteConseil(c: c, couleur: Teinte.page(.sang), symbole: "drop.fill", ouvert: i == 0).id("\(r.date.t) \(c.titre.t)") }
                    Text(mentionConseils).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if !mieux.isEmpty { TitreGroupe("De retour à la normale"); tableau(mieux) }
                if !reste.isEmpty {
                    TitreGroupe(surveille.isEmpty && mieux.isEmpty ? "Vos résultats" : "Le reste")
                    ForEach(reste.reduce(into: [String]()) { if $0.last != $1.famille.t { $0.append($1.famille.t) } }, id: \.self) { f in
                        tableau(reste.filter { $0.famille.t == f }, titre: f)
                    }
                }
                if !r.manquent.l.isEmpty { Text("Pas mesurés cette fois : \(r.manquent.textes.joined(separator: ", ")).").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                documents
                Text("« Mieux » veut dire ici : plus près des valeurs de référence imprimées par le laboratoire. « Stable » : resté dans ces valeurs, ou resté en dehors sans bouger plus que les variations habituelles du corps. Ces repères ne remplacent pas l'avis de votre médecin, qui connaît votre situation.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            }
        }
    }

    private var entete: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) { titre; Spacer(minLength: 16); choix }
            VStack(alignment: .leading, spacing: 8) { titre; choix }
        }
    }
    private var titre: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(r.date.dt.map { Jour.ecrit($0, "d MMMM yyyy") } ?? "").font(.title.bold())
            Text([r.labo.s, "\(r.lignes.l.count) résultats"].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")).foregroundStyle(.secondary).lineLimit(1)
        }
    }
    @ViewBuilder private var choix: some View {
        let jours = r.jours.l, i = jours.firstIndex { $0.date.t == r.date.t } ?? 0
        if jours.count > 1 {
            HStack(spacing: 14) {
                Picker("Prise de sang", selection: Binding(get: { r.date.t }, set: { date = $0; avec = nil })) { ForEach(jours, id: \.date.t) { Text(ecrit($0.date)).tag($0.date.t) } }.fixedSize()
                if i + 1 < jours.count {
                    Picker("Comparer à", selection: $avec) {
                        Text("la fois d'avant").tag(String?.none)
                        Divider()
                        ForEach(jours[(i + 1)...], id: \.date.t) { Text(ecrit($0.date)).tag(String?.some($0.date.t)) }
                    }.fixedSize().help("« La fois d'avant » : la dernière fois où chaque analyse a été faite")
                }
            }
        }
    }
    private func ecrit(_ d: J) -> String { d.dt.map { Jour.ecrit($0, "d MMM yyyy") } ?? "" }

    private func tableau(_ l: [J], titre: String? = nil) -> some View {
        Carte(titre: titre) {
            VStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.element.code.t) { i, x in if i > 0 { Divider() }; LigneSang(x: x) } }
        }
    }

    private var documents: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(r.prises.l, id: \.id.t) { p in
                HStack(spacing: 10) {
                    Image(systemName: p.image.b ? "photo" : "doc.text").foregroundStyle(.secondary)
                    Text(p.fichier.t).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 8)
                    if let u = d.ou[p.id.t] { Button("Ouvrir") { NSWorkspace.shared.open(u) } }
                    Button("Corriger…") { verifie = AVerifier(p: p) }
                }.controlSize(.small).font(.callout)
            }
        }.padding(.horizontal, 4).padding(.top, 6)
    }
}

private struct Bandelette<A: View>: View {
    let symbole, titre, texte: String
    @ViewBuilder var action: A
    var body: some View {
        Carte {
            HStack(spacing: 14) {
                Image(systemName: symbole).font(.title2).foregroundStyle(Teinte.attention)
                VStack(alignment: .leading, spacing: 3) { Text(titre).font(.headline); Text(texte).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                Spacer(minLength: 8)
                action
            }
        }
    }
}

private struct CarteSouci: View {
    let s: DossierSang.Souci
    @State private var mdp = ""
    @State private var erreur: String?
    @State private var enCours = false
    var body: some View {
        Bandelette(symbole: s.protege ? "lock.doc" : "exclamationmark.triangle", titre: s.url.lastPathComponent, texte: erreur ?? (s.protege ? "Ce PDF est \(s.texte)." : "Ce document n'a pas pu être lu : \(s.texte).")) {
            if s.protege {
                SecureField("Mot de passe", text: $mdp).textFieldStyle(.roundedBorder).frame(width: 140).onSubmit(ouvre)
                Button("Lire", action: ouvre).disabled(mdp.isEmpty || enCours)
            } else { Button("Ouvrir") { NSWorkspace.shared.open(s.url) } }
        }
    }
    private func ouvre() { guard !mdp.isEmpty else { return }; enCours = true; Task { erreur = await DossierSang.ici.ouvre(s, mdp); mdp = ""; enCours = false } }
}

/// À quelle prise de sang chaque résultat est comparé.
private func compareA(_ r: J) -> String? {
    guard r.compares.i > 0, let d = r.avec.dt else { return nil }
    let j = Jour.ecrit(d, "d MMMM yyyy")
    return r.choisi.b ? "Comparé au \(j)." : "Comparé au \(j), ou à la dernière fois où l'analyse a été faite."
}

/// La réponse d'abord : mieux, pareil ou moins bien ; puis, sur demande, l'explication de l'IA du Mac.
private struct CarteBilanSang: View {
    let r: J
    let date: String
    let avec: String?
    @State private var ia: String?
    @State private var erreur: String?
    @State private var enCours: Task<Void, Never>?

    var body: some View {
        let t = r.bilan.teinte.i, c = t > 0 ? Teinte.bien : t < 0 ? Teinte.attention : Color.secondary
        Carte {
            HStack(spacing: 14) {
                Image(systemName: t > 0 ? "checkmark.circle.fill" : t < 0 ? "exclamationmark.circle.fill" : "equal.circle.fill").font(.system(size: 34)).foregroundStyle(c)
                VStack(alignment: .leading, spacing: 3) {
                    Text(r.bilan.titre.t).font(.title2.bold())
                    Text(r.bilan.texte.t).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let c = compareA(r) { Text(c).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 8)
                if r.compares.i > 0 { HStack(spacing: 18) { compte(r.mieux.i, "mieux", "arrow.up.heart.fill", Teinte.bien); compte(r.stable.i, "stables", "equal", .secondary); compte(r.moins.i, "moins bien", "exclamationmark.triangle.fill", Teinte.attention) }.fixedSize() }
            }
            Divider()
            if let ia { TexteIA(t: ia); MentionIA() }
            else if enCours != nil { HStack(spacing: 8) { ProgressView().controlSize(.small); Text("L'IA de ce Mac relit vos résultats…").foregroundStyle(.secondary) } }
            else if IA.dispo == .prete {
                HStack(spacing: 12) {
                    Button { explique() } label: { Label("Expliquer simplement", systemImage: "sparkles") }.controlSize(.large)
                    Text(erreur ?? "Écrit par l'IA de ce Mac. Rien n'est envoyé sur Internet.").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            } else { IAAbsente().font(.callout) }
        }
        .onChange(of: "\(date) \(avec ?? "") \(r.lignes.l.count)") { enCours?.cancel(); enCours = nil; ia = nil; erreur = nil }
        #if DEBUG
        .onAppear { if Essai.lit("EXPLIQUE") != nil { explique() } }
        #endif
    }

    private func compte(_ n: Int, _ nom: String, _ s: String, _ c: Color) -> some View {
        VStack(spacing: 1) { HStack(spacing: 4) { Image(systemName: s).font(.caption).foregroundStyle(n > 0 ? c : .secondary); Text("\(n)").font(.chiffre).monospacedDigit() }; Text(nom).font(.caption).foregroundStyle(.secondary) }.accessibilityElement(children: .combine)
    }

    private func explique() {
        erreur = nil
        enCours = Task {
            do {
                var a: [String: Any] = ["sujet": "sang", "date": date]
                a["avec"] = avec
                let faits = try await Moteur.appel("ia.faits", a).t
                let t = try await IA.repond("Explique cette prise de sang en 5 à 8 phrases courtes. Commence par ce qui s'améliore, avec la valeur d'avant et celle d'aujourd'hui. Continue avec chaque résultat TROP HAUT ou TROP BAS : sa valeur, à quoi il sert, et ses causes fréquentes citées dans les faits. Finis par une question utile à poser au médecin sur ces résultats-là.", faits: faits)
                if !Task.isCancelled { ia = t }
            } catch { if !Task.isCancelled { erreur = error.localizedDescription } }
            if !Task.isCancelled { enCours = nil }
        }
    }
}

/// Nom d'une analyse. La précision entre parenthèses passe dessous, en petit : « Cholestérol LDL », puis « mauvais ».
private struct NomSang: View {
    let t: String
    private var morceaux: (String, String?) {
        guard t.hasSuffix(")"), let r = t.range(of: " (", options: .backwards) else { return (t, nil) }
        let p = t[r.upperBound...].dropLast()
        return p.count > 2 ? (String(t[..<r.lowerBound]), String(p)) : (t, nil)
    }
    var body: some View {
        let (n, p) = morceaux
        VStack(alignment: .leading, spacing: 1) {
            Text(n).fontWeight(.medium)
            if let p { Text(p).font(.caption).foregroundStyle(.secondary) }
        }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
}

/// Le résultat contre celui d'avant. Les mots viennent du moteur : les mêmes sur le Mac et l'iPhone.
private struct EvolutionSang: View {
    let x: J
    var body: some View {
        let s = x.sens.i
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if let v = x.verdict.s, v != "inconnu" { Image(systemName: s > 0 ? "arrow.up.heart.fill" : s < 0 ? "exclamationmark.triangle.fill" : "equal").imageScale(.small) }
                Text(x.court.t)
            }.foregroundStyle(s > 0 ? Teinte.bien : s < 0 ? Teinte.attention : .secondary)
            if let d = x.avant.dit.s { Text(d).foregroundStyle(.secondary).monospacedDigit() }
        }.font(.caption).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
}

/// Un résultat : valeur, place dans les valeurs de référence, évolution. Un clic ouvre l'historique et l'explication.
struct LigneSang: View {
    let x: J
    @State private var ouvert = false

    private var teinte: Color { (x.etat.d ?? 0) == 0 ? Teinte.bien : Teinte.attention }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.snappy) { ouvert.toggle() } } label: {
                ViewThatFits(in: .horizontal) { large; etroit }.padding(.vertical, 9).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityHint(ouvert ? "Fermer le détail" : "Voir l'historique")
            if ouvert { detail.padding(.bottom, 14).padding(.top, 4) }
        }
        #if DEBUG
        .onAppear { if Essai.lit("OUVRE") == x.code.t { ouvert = true } }
        #endif
    }

    private var large: some View {
        HStack(spacing: 14) {
            // Largeur idéale fixe : toutes les lignes choisissent la même mise en page, quel que soit leur nom
            NomSang(t: x.nom.t).frame(minWidth: 170, idealWidth: 170, maxWidth: .infinity, alignment: .leading)
            valeur.frame(width: 125, alignment: .trailing)
            Reglette(x: x).frame(width: 130)
            EvolutionSang(x: x).frame(width: 210, alignment: .leading)
            fleche
        }
    }
    private var etroit: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) { NomSang(t: x.nom.t); Spacer(minLength: 8); valeur.layoutPriority(1); fleche }
            HStack(spacing: 14) { Reglette(x: x).frame(width: 120); EvolutionSang(x: x); Spacer(minLength: 0) }
        }
    }
    private var fleche: some View { Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary).rotationEffect(.degrees(ouvert ? 90 : 0)) }

    private var valeur: some View {
        HStack(spacing: 5) {
            if let e = x.etat.d, e != 0 { Image(systemName: e > 0 ? "arrow.up.circle.fill" : "arrow.down.circle.fill").foregroundStyle(Teinte.attention).accessibilityLabel(e > 0 ? "au-dessus" : "en dessous") }
            Text(x.texte.t).fontWeight(.semibold).monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
        }
    }

    /// « Se rapproche des valeurs de référence depuis le 20 mai 2026 (− 12 %). »
    private var evolue: String? {
        guard let a = x.avant.date.dt else { return nil }
        let depuis = "depuis le \(Jour.ecrit(a, "d MMMM yyyy"))", p = x.pourcent.d.map { abs($0) < 0.5 ? "moins de 1 % d'écart" : "\($0 > 0 ? "+" : "−") \(nombre(abs($0))) %" }
        if x.verdict.t == "inconnu" { return p.map { "\($0.maj) \(depuis)." } }
        let mot = x.court.t.hasPrefix("De trop") ? x.court.t : x.mot.t
        return "\(mot) \(depuis)" + (p.map { " (\($0)\(x.petit.b ? ", dans les variations habituelles" : ""))" } ?? "") + "."
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 10) {
            if x.serie.l.count > 1 { CourbeSang(x: x).frame(height: 170) }
            VStack(alignment: .leading, spacing: 4) {
                if !x.bornes.t.isEmpty { Text("Valeurs de référence du laboratoire : \(x.bornes.t)").foregroundStyle(.secondary) }
                if let p = evolue { Text(p) }
                if let c = x.avant.converti.s { Text("Le laboratoire avait écrit \(x.avant.texte.t), soit environ \(c).").foregroundStyle(.secondary) }
                if !x.role.t.isEmpty { Text(x.role.t) }
                if !x.causes.t.isEmpty { Text("Causes fréquentes : \(x.causes.t)") }
            }.font(.callout).fixedSize(horizontal: false, vertical: true)
            if !x.gestes.l.isEmpty { Text("Que faire ?").font(.headline); Gestes(l: x.gestes.textes); AvisMedecin(t: x.medecin.t, presse: 0) }
        }
    }
}

/// Place du résultat par rapport aux valeurs de référence ; le point pâle est le résultat auquel on compare.
private struct Reglette: View {
    let x: J
    private func place(_ v: Double, _ b: Double?, _ h: Double?) -> Double {
        let p: Double
        switch (b, h) {
        case (let b?, let h?): p = 0.25 + 0.5 * (v - b) / max(h - b, 1e-9)
        case (nil, let h?): p = 0.7 * v / max(h, 1e-9)
        case (let b?, nil): p = v < b ? 0.3 * v / max(b, 1e-9) : 0.3 + 0.7 * (1 - b / max(v, 1e-9))
        default: return 0.5
        }
        return min(0.96, max(0.04, p))
    }
    var body: some View {
        let b = x.bas.d, h = x.haut.d
        if let v = x.v.d, b != nil || h != nil {
            let zone = b != nil && h != nil ? (0.25, 0.75) : h != nil ? (0.0, 0.7) : (0.3, 1.0)
            let avant = x.avant, pareil = (avant.bas.d == nil) == (b == nil) && (avant.haut.d == nil) == (h == nil)
            GeometryReader { g in
                let w = g.size.width, y = g.size.height / 2
                Capsule().fill(Teinte.piste).frame(height: 5).position(x: w / 2, y: y)
                Capsule().fill(Teinte.bien.opacity(0.38)).frame(width: w * (zone.1 - zone.0), height: 5).position(x: w * (zone.0 + zone.1) / 2, y: y)
                if let a = avant.v.d { Circle().fill(Color.secondary.opacity(0.5)).frame(width: 7, height: 7).position(x: w * place(a, pareil ? avant.bas.d : b, pareil ? avant.haut.d : h), y: y) }
                Circle().fill(x.etat.d.map { $0 == 0 ? Teinte.bien : Teinte.attention } ?? Color.secondary).stroke(Teinte.carte, lineWidth: 2).frame(width: 12, height: 12).position(x: w * place(v, b, h), y: y)
            }.frame(height: 14).help("Zone verte : valeurs de référence (\(x.bornes.t)). Point pâle : le résultat d'avant.").accessibilityHidden(true)
        } else { Text("sans référence").font(.caption).foregroundStyle(.tertiary).frame(maxWidth: .infinity) }
    }
}

private struct CourbeSang: View {
    let x: J
    @State private var vu: Date?
    var body: some View {
        let l = x.serie.l.compactMap { p in p.date.dt.map { (d: $0, p: p) } }
        let proche = vu.flatMap { v in l.min { abs($0.d.timeIntervalSince(v)) < abs($1.d.timeIntervalSince(v)) } }
        let v = l.flatMap { [$0.p.v.d, $0.p.bas.d, $0.p.haut.d].compactMap { $0 } }
        let bas = v.min() ?? 0, haut = v.max() ?? 1, marge = max((haut - bas) * 0.15, abs(haut) * 0.02)
        Chart {
            if let f = l.last?.p, f.bas.d != nil || f.haut.d != nil {
                RectangleMark(yStart: .value("Bas", f.bas.d ?? max(0, bas - marge)), yEnd: .value("Haut", f.haut.d ?? haut + marge)).foregroundStyle(Teinte.bien.opacity(0.10))
            }
            ForEach(l, id: \.d) { LineMark(x: .value("Date", $0.d), y: .value("Valeur", $0.p.v.n)).lineStyle(StrokeStyle(lineWidth: 2)).foregroundStyle(Teinte.page(.sang)) }
            ForEach(l, id: \.d) { PointMark(x: .value("Date", $0.d), y: .value("Valeur", $0.p.v.n)).symbolSize(60).foregroundStyle(($0.p.etat.d ?? 0) == 0 ? Teinte.page(.sang) : Teinte.attention) }
            if let q = proche {
                RuleMark(x: .value("Date", q.d)).foregroundStyle(Color.secondary.opacity(0.35)).annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) { Bulle(titre: Jour.ecrit(q.d, "d MMMM yyyy"), lignes: [q.p.texte.t]) }
            }
        }
        .chartYScale(domain: max(0, bas - marge)...(haut + marge))
        .chartXScale(range: .plotDimension(padding: 14))
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine().foregroundStyle(Teinte.trait); AxisValueLabel() } }
        .chartYAxisLabel(x.unite.t)
        .modifier(Survol(date: $vu))
        .accessibilityLabel("Historique, zone verte : valeurs de référence")
    }
}

// ---------- Vérification ----------

/// Le document d'un côté, ce qui a été lu de l'autre : on corrige, on retire, on accepte.
private struct FicheVerification: View {
    let p: J
    let fini: () -> Void
    @Environment(\.dismiss) private var ferme
    @State private var date = Jour.aujourdhui
    @State private var labo = ""
    @State private var l: [Resultat] = []
    @State private var erreur: String?
    @State private var retire = false

    struct Resultat: Identifiable {
        let id = UUID(), brut: J
        var valeur, bas, haut: String
        init(_ j: J) { brut = j; valeur = Self.ecrit(j.valeur.d); bas = Self.ecrit(j.bas.d); haut = Self.ecrit(j.haut.d) }
        static func ecrit(_ v: Double?) -> String { v.map { $0.formatted(.number.precision(.fractionLength(0...5)).grouping(.never).locale(Locale(identifier: "fr_FR"))) } ?? "" }
        static func lit(_ s: String) -> Double? { Double(s.filter { !$0.isWhitespace }.replacingOccurrences(of: ",", with: ".")) }
        static func bon(_ s: String, vide: Bool) -> Bool { s.trimmingCharacters(in: .whitespaces).isEmpty ? vide : (lit(s).map { $0 >= 0 && $0.isFinite } ?? false) }
        var bon: Bool { Self.bon(valeur, vide: false) && Self.bon(bas, vide: true) && Self.bon(haut, vide: true) }
        var json: [String: Any] {
            var o = brut.objet
            o["valeur"] = Self.lit(valeur) ?? 0; o["bas"] = Self.lit(bas) as Any? ?? NSNull(); o["haut"] = Self.lit(haut) as Any? ?? NSNull()
            for k in ["douteuse", "texte", "bornes"] { o[k] = nil }
            return o
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if let u = DossierSang.ici.ou[p.id.t] { Apercu(url: u).frame(minWidth: 360, maxWidth: .infinity); Divider() }
                droite.frame(width: 500)
            }
            Divider()
            HStack {
                Button("Retirer de DomoTech…", role: .destructive) { retire = true }
                    .confirmationDialog("Retirer ces résultats de DomoTech ?", isPresented: $retire) { Button("Retirer", role: .destructive) { Task { if await Modele.ici.fait("sang.retire", ["id": p.id.t]) != nil { fini(); ferme() } } } } message: { Text("Le document reste dans votre dossier.") }
                Spacer()
                if let erreur { Text(erreur).foregroundStyle(Teinte.mal).lineLimit(2) }
                Button("Annuler") { ferme() }.keyboardShortcut(.cancelAction)
                Button(p.valide.b ? "Enregistrer" : "C'est juste, ajouter") { enregistre() }.keyboardShortcut(.defaultAction).disabled(l.isEmpty || !l.allSatisfy(\.bon))
            }.padding(14)
        }
        .frame(minWidth: 860, idealWidth: 1000, minHeight: 540, idealHeight: 660)
        .onAppear {
            date = p.date.dt ?? Jour.aujourdhui; labo = p.labo.t
            // Les valeurs douteuses d'abord
            l = p.valeurs.l.filter(\.douteuse.b).map(Resultat.init) + p.valeurs.l.filter { !$0.douteuse.b }.map(Resultat.init)
        }
    }

    private var droite: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(p.valide.b ? "Corriger les résultats" : "Vérifier les résultats").font(.title2.bold())
            if !p.motif.t.isEmpty { Label("Vérification demandée : \(p.motif.t).", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Teinte.attention).fixedSize(horizontal: false, vertical: true) }
            HStack {
                DatePicker("Prélèvement du", selection: $date, in: ...Jour.aujourdhui, displayedComponents: .date).fixedSize()
                TextField("Laboratoire", text: $labo).textFieldStyle(.roundedBorder)
            }
            HStack(spacing: 8) { Text("Analyse").frame(maxWidth: .infinity, alignment: .leading); Text("Résultat").frame(width: 72); Text("Unité").frame(width: 62, alignment: .leading); Text("Référence").frame(width: 120); Color.clear.frame(width: 16, height: 1) }.font(.caption).foregroundStyle(.secondary)
            ScrollView {
                LazyVStack(spacing: 7) {
                    ForEach($l) { $x in
                        HStack(spacing: 8) {
                            HStack(spacing: 4) {
                                if x.brut.douteuse.b { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Teinte.attention).help("À vérifier de près") }
                                Text(x.brut.nom.t).lineLimit(2)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            HStack(spacing: 2) { if !x.brut.op.t.isEmpty { Text(x.brut.op.t) }; champ($x.valeur, false) }.frame(width: 72)
                            Text(x.brut.unite.t).font(.caption).foregroundStyle(.secondary).lineLimit(1).frame(width: 62, alignment: .leading)
                            HStack(spacing: 4) { champ($x.bas, true); Text("à").foregroundStyle(.secondary); champ($x.haut, true) }.frame(width: 120)
                            Button { l.removeAll { $0.id == x.id } } label: { Image(systemName: "minus.circle") }.buttonStyle(.plain).foregroundStyle(.secondary).help("Enlever ce résultat").accessibilityLabel("Enlever \(x.brut.nom.t)")
                        }
                    }
                }.padding(.trailing, 6)
            }
        }.padding(18)
    }

    private func champ(_ t: Binding<String>, _ vide: Bool) -> some View {
        TextField("", text: t).textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).monospacedDigit().foregroundStyle(Resultat.bon(t.wrappedValue, vide: vide) ? Color.primary : Teinte.mal)
    }

    private func enregistre() {
        Task {
            do { _ = try await Moteur.appel("sang.corrige", ["id": p.id.t, "date": Jour.texte(date), "labo": labo, "valeurs": l.map(\.json)]); fini(); ferme() }
            catch { erreur = error.localizedDescription }
        }
    }
}

/// Le document d'origine, à côté de ce qui a été lu.
private struct Apercu: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        if let d = PDFDocument(url: url) { v.document = d }
        else if let i = NSImage(contentsOf: url), let p = PDFPage(image: i) { let d = PDFDocument(); d.insert(p, at: 0); v.document = d }
        return v
    }
    func updateNSView(_ v: PDFView, context: Context) {}
}
