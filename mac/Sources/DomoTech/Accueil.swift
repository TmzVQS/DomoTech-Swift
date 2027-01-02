import SwiftUI

struct Accueil: View {
    @Bindable var m = Modele.ici
    @State private var sante = J()
    @State private var sport = J()
    @State private var rdv = J()
    @State private var repas = J()
    @State private var musique = J()
    @State private var analyse = J()
    @State private var repasSante = J()
    @State private var sang = J()
    @State private var soin = J()
    /// Le ressenti est facultatif : il se retire de cette page.
    @AppStorage("alertesVues") private var alertesVues = ""
    @AppStorage("ressentiAccueil") private var ressenti = true

    var body: some View {
        Defile {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date().formatted(.dateTime.hour(.twoDigits(amPM: .omitted))).hasPrefix("0") || Jour.cal.component(.hour, from: Date()) < 18 ? "Bonjour" : "Bonsoir").font(.largeTitle.bold())
                Text(Jour.ecrit(Jour.aujourdhui, "EEEE d MMMM yyyy").maj).foregroundStyle(.secondary)
            }
            if m.etat.maj.version.s != nil { BandeMaj() }
            if rien { PremierPas() }
            Fraicheur()
            let alertes = CarteAlertes.restent(soin.vie.alertes.l, alertesVues)
            if !alertes.isEmpty { CarteAlertes(l: alertes) }
            if !soin.journee.nul, !m.etat.sante.vide.b {
                Button { m.page = .bouger } label: { CarteJournee(j: soin.journee).contentShape(Rectangle()) }.buttonStyle(.carte)
                if !soin.vie.reserve.nul { CarteReserve(r: soin.vie.reserve) }
                // Le dimanche et le lundi, le bilan attend son objectif
                if soin.semaine.choisi.nul, !soin.semaine.lignes.l.isEmpty, [1, 2].contains(Jour.cal.component(.weekday, from: Jour.aujourdhui)) { CarteBilanSemaine(s: soin.semaine) }
                else if !soin.objectif.nul { CarteObjectif(o: soin.objectif) }
            }
            if let t = soin.bien.soutien.s { CarteSoutien(texte: t) }
            if ressenti, !m.etat.sante.vide.b { CarteRessenti(marques: soin.bien.marques.textes).contextMenu { Button("Ne plus proposer ici (toujours dans Bien-être)") { ressenti = false } } }
            let bilans = Bilan.lit(analyse)
            if !bilans.isEmpty { TitreVisuel(titre: "Où vous en êtes", c: .bilans); BilansEnBref(l: bilans) { m.page = .analyses } }
            TitreGroupe("En bref")
            Grille(mini: 360) {
                if sante.anneaux.donnees.b { Button { m.page = .sante } label: { CarteAnneaux(a: sante.anneaux).contentShape(Rectangle()) }.buttonStyle(.carte).pinceau(.activite) }
                if !sante.nuit.nul { Button { m.page = .sante } label: { CarteNuit(nuit: sante.nuit) }.buttonStyle(.carte).pinceau(.sommeil) }
                if !rdv.l.isEmpty { prochains }
                if let s = sport.seances.l.first {
                    Carte(titre: "Sport ce mois-ci", symbole: "figure.run", couleur: Teinte.page(.sport)) {
                        HStack(spacing: 24) { mini("Séances", nombre(sport.total.seances.n)); mini("Durée", duree(minutes: sport.total.minutes.n)); if sport.total.km.n > 0 { mini("Distance", "\(nombre(sport.total.km.n, 1)) km") } }
                        Divider()
                        Button { m.seanceVoulue = s.id.t; m.page = .sport } label: { LigneSeance(s: s) }.buttonStyle(.plain)
                    }
                }
                if repasSante.jours.i > 0 {
                    Button { m.page = .repas } label: {
                        Carte(titre: "Repas cette semaine", symbole: "fork.knife", couleur: Teinte.page(.repas), note: "moyenne par jour") {
                            let x = repasSante.moyenne
                            HStack(spacing: 24) { mini("Énergie", "\(nombre(x.kcal.n)) kcal"); mini("Protéines", "\(nombre(x.proteines.n)) g"); mini("Glucides", "\(nombre(x.glucides.n)) g"); mini("Lipides", "\(nombre(x.lipides.n)) g") }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.carte)
                } else { resume("Repas cette semaine", "fork.knife", .repas, repas) }
                if let d = sang.date.dt {
                    Button { m.page = .sang } label: {
                        Carte(titre: "Dernière prise de sang", symbole: "drop.fill", couleur: Teinte.page(.sang), note: Jour.court(d)) {
                            VStack(alignment: .leading, spacing: 3) { Text(sang.bilan.titre.t).font(.title3.weight(.semibold)); Text(sang.bilan.texte.t).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.carte)
                }
                resume("Musique cette semaine", "music.note", .musique, musique)
            }
            if !analyse.faits.l.isEmpty { TitreGroupe("À retenir cette semaine"); CarteFaits(l: analyse.faits.l, max: 3) }
            if analyse.forme.total.i > 0 || !(sang.conseils.l + analyse.conseils.liste.l).isEmpty {
                TitreGroupe("Pour aller mieux")
                if analyse.forme.total.i > 0 { Button { m.page = .forme } label: { CarteForme(f: analyse.forme) }.buttonStyle(.carte) }
                if !(sang.conseils.l + analyse.conseils.liste.l).isEmpty { CarteConseils(sang: sang.conseils.l, sante: analyse.conseils.liste.l) }
            }
            if !sante.mesures.l.isEmpty {
                TitreGroupe("Dernières mesures")
                let cles = (UserDefaults.standard.string(forKey: "epingles") ?? "steps,distance,sleep_total,hr_resting").split(separator: ",").prefix(4)
                Grille { ForEach(cles.compactMap { c in sante.mesures.l.first { $0.cle.t == c } }, id: \.cle.t) { x in Button { m.mesureVoulue = x.cle.t; m.page = .sante } label: { CarteMesure(x: x) }.buttonStyle(.carte) } }
            }
        }
        .navigationTitle("Aujourd'hui")
        .task(id: m.vSante) {
            async let a = Moteur.page("sante.mesures"), b = Moteur.page("analyse"), c = Moteur.page("repas.sante", ["periode": "week"]), d = Moteur.page("sang"), e = Moteur.page("sport.bilan", ["periode": "month"])
            guard let a = await a, let b = await b, let c = await c, let d = await d, let e = await e else { return }
            (sante, analyse, repasSante, sang, sport) = (a, b, c, d, e)
        }
        .task(id: m.vSante) { repeat { if let x = await Moteur.page("bienetre") { soin = x } } while (try? await Task.sleep(for: .seconds(600))) != nil }
        .task(id: m.vEtat) {
            async let a = Moteur.page("cal.prochains", ["n": 4]), b = Moteur.page("rapport", ["source": "nutrifood", "periode": "week"]), c = Moteur.page("rapport", ["source": "melodyx", "periode": "week"])
            guard let a = await a, let b = await b, let c = await c else { return }
            (rdv, repas, musique) = (a, b, c)
            // « dans 20 minutes » vieillit tout seul ; la page fermée, la boucle s'arrête
            while (try? await Task.sleep(for: .seconds(300))) != nil { if let x = await Moteur.page("cal.prochains", ["n": 4]) { rdv = x } }
        }
    }

    private var rien: Bool { m.etat.sante.iphone.nul && m.etat.sante.vide.b && m.etat.sources.objet.values.allSatisfy { $0 is NSNull } }

    private func mini(_ n: String, _ v: String) -> some View { VStack(alignment: .leading, spacing: 1) { Text(n).font(.caption).foregroundStyle(.secondary); Text(v).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit() } }

    private var prochains: some View {
        Carte(titre: "Prochains rendez-vous", symbole: "calendar", couleur: Teinte.page(.calendrier)) {
            ForEach(Array(rdv.l.enumerated()), id: \.offset) { _, o in
                Button { m.jourVoulu = o.jour.dt; m.page = .calendrier } label: {
                    HStack(spacing: 10) {
                        Capsule().fill(Teinte.argb(o.couleur.i)).frame(width: 4, height: 32)
                        VStack(alignment: .leading, spacing: 1) { Text(o.titre.t).fontWeight(.medium).lineLimit(1); Text("\(o.jourLong.t.maj) · \(o.quand.t)").font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                        Spacer(minLength: 6)
                        Text(o.relatif.t).font(.caption).foregroundStyle(.secondary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.carte)
            }
        }
    }

    @ViewBuilder private func resume(_ t: String, _ s: String, _ p: Page, _ r: J) -> some View {
        if r.etat.t == "pret", !r.rapport.kpis.l.isEmpty {
            Button { m.page = p } label: {
                Carte(titre: t, symbole: s, couleur: Teinte.page(p)) {
                    Grille(mini: 110) { ForEach(r.rapport.kpis.l.prefix(3), id: \.label.t) { k in mini(k.label.t, "\(k.value.t) \(k.unit.t)") } }
                    if let x = r.rapport.recap.textes.first { Text(x).font(.callout).foregroundStyle(.secondary).lineLimit(2) }
                }.contentShape(Rectangle())
            }.buttonStyle(.carte)
        }
    }
}

/// Premier lancement : deux gestes, dans l'ordre.
struct PremierPas: View {
    @Bindable var m = Modele.ici
    var body: some View {
        Carte(titre: "Bienvenue dans DomoTech") {
            Text("Votre santé, vos repas, votre musique et votre calendrier, réunis sur ce Mac. Rien ne passe par Internet : vos appareils parlent directement au Mac, sur le Wi-Fi de la maison.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            etape("1", "Reliez votre iPhone", "Pour la santé et le sport, avec l'app Moni-vie.")
            etape("2", "Reliez NutriFood, MéloDyx et Calendrimoi", "Pour les repas, la musique et les rendez-vous, avec un QR code ou un fichier de sauvegarde.")
            Button("Commencer") { m.page = .relier }.buttonStyle(.borderedProminent).controlSize(.large)
        }
    }
    private func etape(_ n: String, _ t: String, _ d: String) -> some View {
        HStack(alignment: .top, spacing: 12) { Text(n).font(.headline).frame(width: 26, height: 26).background(.tint.opacity(0.15), in: .circle); VStack(alignment: .leading) { Text(t).fontWeight(.medium); Text(d).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) } }
    }
}

struct BandeMaj: View {
    @Bindable var m = Modele.ici
    var body: some View {
        Carte {
            HStack(spacing: 12) {
                Image(systemName: "arrow.down.circle.fill").font(.title2).foregroundStyle(.tint)
                VStack(alignment: .leading) { Text("DomoTech \(m.etat.maj.version.t) est disponible").fontWeight(.medium); Text("L'appli se remplace et se rouvre toute seule.").font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Button("Voir et installer") { MiseAJour.ici.ouvre(connue: m.etat.maj) }.buttonStyle(.borderedProminent)
            }
        }
    }
}

/// Un score en bref, sur la page Résumé.
struct TuileBilan: View {
    let b: Bilan
    var body: some View {
        Carte {
            HStack(spacing: 14) {
                Jauge(b: b, taille: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Label { Text(b.id == "charge" ? "Entraînement" : b.nom).lineLimit(1) } icon: { Image(systemName: b.symbole) }.font(.callout.weight(.semibold)).foregroundStyle(b.couleur)
                    Label { Text(b.d.mot.t) } icon: { Image(systemName: b.signe).foregroundStyle(b.teinte.vif) }.font(.title3.weight(.semibold))
                }
                Spacer(minLength: 0)
            }
        }.contentShape(Rectangle()).help(b.d.conseil.t).accessibilityElement(children: .combine)
    }
}
