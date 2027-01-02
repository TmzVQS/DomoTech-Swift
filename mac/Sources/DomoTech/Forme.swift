import SwiftUI

/// État d'un repère : 2 atteint, 1 à viser, 0 à montrer au médecin. Toujours un mot et un signe, jamais la couleur seule.
private func signe(_ e: Int) -> (mot: String, symbole: String, couleur: Color) {
    e > 1 ? ("Atteint", "checkmark.circle.fill", Teinte.bien) : e > 0 ? ("À viser", "arrow.up.forward.circle.fill", Teinte.attention) : ("À voir avec votre médecin", "stethoscope.circle.fill", Teinte.mal)
}

/// Ce que l'on peut viser pour être en forme, d'après l'âge, le sexe et la taille inscrits dans Santé (calculs : moteur, `forme.rs`).
struct Forme: View {
    @Bindable var m = Modele.ici
    @State private var r = J()
    var body: some View {
        Group {
            if r.nul && m.etat.sante.ouvert.b { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
            else if m.etat.sante.vide.b || r.nul { SansSante(quoi: "vos repères") }
            else { page(r.forme) }
        }
        .navigationTitle("Être en forme")
        .task(id: "\(m.vSante) \(m.etat.sources.nutrifood.date.n)") { if let x = await Moteur.page("analyse") { r = x.nul ? J([String: Any]()) : x } }
    }
    private func page(_ f: J) -> some View {
        Defile {
            Fraicheur()
            CarteProfil(f: f)
            CarteVie { if !$0.endurance.nul { CarteEndurance(e: $0.endurance) } }
            if !f.liste.l.isEmpty { TitreGroupe("Ce que vous pouvez viser"); Grille(mini: 340) { ForEach(f.liste.l, id: \.cle.t) { CarteRepere(r: $0) } } }
            if !f.effort.nul { TitreGroupe("Pendant le sport"); CarteEffort(e: f.effort) }
            Text(mentionConseils).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Le profil utilisé, à vérifier d'un coup d'œil, et ce qui manque.
struct CarteProfil: View {
    let f: J
    var body: some View {
        let p = f.profil
        let l = [p.age.d.map { "\(nombre($0)) ans" }, p.sexe.s, p.taille.d.map { "\(nombre($0)) cm" }, p.poids.d.map { "\(nombre($0, 1)) kg" + (p.pesee.dt.map { " (pesée du \(Jour.ecrit($0, "d MMMM")))" } ?? "") }].compactMap { $0 }
        Carte(titre: "D'après votre profil dans Santé", symbole: "person.crop.circle.fill", couleur: .accentColor, aide: "Ces repères dépendent de votre âge, de votre sexe, de votre taille et de votre poids. Une erreur ici fausse tout le reste : corrigez-la sur l'iPhone, dans l'app Santé, puis envoyez de nouveau depuis Moni-vie.") {
            if !l.isEmpty { Text(l.joined(separator: " · ").maj).font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true) }
            if f.total.i > 0 { Text("\(f.atteints.i) repère\(f.atteints.i > 1 ? "s" : "") sur \(f.total.i) atteint\(f.atteints.i > 1 ? "s" : "").").foregroundStyle(.secondary) }
            Text("Une erreur ? Ces chiffres viennent de l'app Santé de l'iPhone : touchez votre photo, puis Détails de santé (âge, sexe) ; taille et poids s'y ajoutent avec la recherche. Envoyez ensuite de nouveau depuis Moni-vie.").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if p.age.nul && p.sexe.nul { Text("Déjà remplis ? Mettez Moni-vie à jour sur l'iPhone (2.4.0 ou plus récente), ouvrez-la une fois et acceptez la demande de Santé.").font(.callout).fixedSize(horizontal: false, vertical: true) }
            ForEach(f.manque.textes, id: \.self) { t in
                Label { Text(t).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "info.circle.fill").foregroundStyle(Teinte.attention) }.font(.callout)
            }
        }
    }
}

struct CarteRepere: View {
    let r: J
    var body: some View {
        let fam = Famille.de(r.famille.t), s = signe(r.etat.i)
        Carte(titre: r.nom.t, symbole: fam.symbole, couleur: fam.couleur, aide: r.pourquoi.t) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { valeur; Spacer(minLength: 10); etat(s) }
                VStack(alignment: .leading, spacing: 4) { valeur; etat(s) }
            }
            BarreRepere(r: r, couleur: s.couleur)
            Text("Repère : \(r.cible.t)").font(.callout.weight(.medium))
            Text(r.texte.t).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
    private var valeur: some View { Text(r.valeur.t).font(.chiffre).monospacedDigit().lineLimit(1) }
    private func etat(_ s: (mot: String, symbole: String, couleur: Color)) -> some View {
        Label { Text(s.mot) } icon: { Image(systemName: s.symbole).foregroundStyle(s.couleur) }.font(.callout.weight(.semibold)).lineLimit(1)
    }
}

/// La zone à viser en vert, et le point où l'on en est.
struct BarreRepere: View {
    let r: J
    let couleur: Color
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, a = r.min.n, z = max(r.max.n, a + 0.001)
            let x = { (v: Double) in w * min(1, max(0, (v - a) / (z - a))) }
            let bas = x(r.bas.d ?? a), haut = x(r.haut.d ?? z)
            ZStack(alignment: .leading) {
                Capsule().fill(Teinte.piste).frame(height: 8)
                Capsule().fill(Teinte.bien.opacity(0.45)).frame(width: max(8, haut - bas), height: 8).offset(x: bas)
                Circle().fill(couleur).stroke(Teinte.carte, lineWidth: 2.5).frame(width: 16, height: 16).offset(x: min(w - 16, max(0, x(r.v.n) - 8)))
            }.frame(maxHeight: .infinity)
        }.frame(height: 16).accessibilityHidden(true)
    }
}

/// Le pouls à viser pendant le sport.
struct CarteEffort: View {
    let e: J
    var body: some View {
        Carte(titre: "Votre pouls pendant l'effort", symbole: "heart.circle.fill", couleur: Famille.de("coeur").couleur, aide: "Ces zones sont une part de votre pouls maximal : 64 à 76 % pour un effort modéré, 77 à 93 % pour un effort soutenu. Visez 150 minutes modérées par semaine, ou 75 minutes soutenues, ou un mélange.") {
            Grille(mini: 240) {
                ForEach(e.zones.l, id: \.nom.t) { z in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(z.nom.t).font(.callout).foregroundStyle(.secondary)
                        HStack(alignment: .firstTextBaseline, spacing: 4) { Text("\(nombre(z.de.n)) à \(nombre(z.a.n))").font(.chiffre).monospacedDigit(); Text("bpm").font(.callout).foregroundStyle(.secondary) }
                        Text(z.texte.t).font(.callout).fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                }
            }
            Text(e.note.t).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Sur le Résumé : combien de repères atteints, et les prochains à viser.
struct CarteForme: View {
    let f: J
    var body: some View {
        let l = f.liste.l.filter { $0.etat.i < 2 }.prefix(3)
        Carte(titre: "Être en forme", symbole: "target", couleur: Teinte.bien, note: "\(f.atteints.i) sur \(f.total.i) repères atteints") {
            if l.isEmpty { Label("Tous vos repères sont atteints. Continuez comme ça.", systemImage: "checkmark.circle.fill").foregroundStyle(.secondary) }
            ForEach(l, id: \.cle.t) { r in
                let fam = Famille.de(r.famille.t)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: fam.symbole).foregroundStyle(fam.couleur).frame(width: 22)
                    Text(r.nom.t).fontWeight(.medium)
                    Spacer(minLength: 8)
                    Text("\(r.valeur.t), à viser : \(r.cible.t)").foregroundStyle(.secondary).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                }.font(.callout)
            }
        }.contentShape(Rectangle())
    }
}
