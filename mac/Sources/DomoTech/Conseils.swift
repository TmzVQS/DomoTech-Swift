import SwiftUI

/// Un conseil : le constat chiffré, ce que l'on peut faire soi-même, et quand voir le médecin. Un toucher déplie les gestes.
struct CarteConseil: View {
    let c: J
    var couleur: Color
    var symbole: String
    @State var ouvert: Bool

    var body: some View {
        Carte {
            Button { withAnimation(.snappy) { ouvert.toggle() } } label: {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: symbole).foregroundStyle(couleur.vif).frame(width: 24).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(c.titre.t).font(.headline)
                        Text(c.constat.t).font(.callout).foregroundStyle(.secondary)
                    }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary).rotationEffect(.degrees(ouvert ? 90 : 0)).accessibilityHidden(true)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityHint(ouvert ? "Fermer les conseils" : "Voir les conseils")
            if ouvert || c.presse.i > 0 { VStack(alignment: .leading, spacing: 10) { if ouvert { Gestes(l: c.gestes.textes) }; AvisMedecin(t: c.medecin.t, presse: c.presse.i) } }
        }
    }
}

/// Ce que l'on peut faire soi-même, un geste par ligne.
struct Gestes: View {
    let l: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(l, id: \.self) { g in
                Label { Text(g).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Teinte.bien.vif) }
            }
        }.font(.callout).multilineTextAlignment(.leading)
    }
}

/// Quand et pourquoi en parler au médecin ; en rouge si c'est pour aujourd'hui.
struct AvisMedecin: View {
    let t: String
    let presse: Int
    var body: some View {
        if !t.isEmpty {
            let c = presse > 1 ? Teinte.mal : presse > 0 ? Teinte.attention : Color.secondary
            Label { Text(t).fontWeight(presse > 0 ? .medium : .regular).foregroundStyle(presse > 0 ? .primary : .secondary).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "stethoscope").foregroundStyle(c) }
                .font(.callout).multilineTextAlignment(.leading)
                .padding(10).frame(maxWidth: .infinity, alignment: .leading).background(c.opacity(0.1), in: .rect(cornerRadius: 12))
        }
    }
}

/// Repères valables pour tous, même sans mesure.
struct CarteBases: View {
    let l: [String]
    var body: some View { Carte(titre: "Les bases, pour tout le monde", symbole: "leaf.fill", couleur: Teinte.bien) { Gestes(l: l) } }
}

let mentionConseils = "Repères de l'Assurance maladie, de Santé publique France, de la Haute Autorité de santé, de l'Anses et de l'OMS, pour un adulte. En cas de grossesse, de maladie suivie ou de traitement, les consignes de votre médecin passent avant."

/// Conseils tirés des mesures, dans les Analyses (calculs : moteur, `conseils.rs`).
struct ConseilsMesures: View {
    let c: J
    var body: some View {
        let l = c.liste.l
        TitreGroupe("Conseils pour vous")
        if l.isEmpty { Carte { Label("Rien à corriger dans ce que DomoTech mesure. Continuez comme ça.", systemImage: "checkmark.circle.fill").foregroundStyle(.secondary) } }
        ForEach(Array(l.enumerated()), id: \.element.titre.t) { i, x in let f = Famille.de(x.cle.t); CarteConseil(c: x, couleur: f.couleur, symbole: f.symbole, ouvert: i == 0) }
        if !c.bien.l.isEmpty { Carte(titre: "Ce qui va bien", symbole: "hand.thumbsup.fill", couleur: Teinte.bien) { Gestes(l: c.bien.textes) } }
        CarteBases(l: c.bases.textes)
        Text(mentionConseils).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

/// Les premiers conseils, sur le Résumé.
struct CarteConseils: View {
    let sang, sante: [J]
    var body: some View {
        let l = (sang + sante).enumerated().sorted { ($0.element.presse.i, $1.offset) > ($1.element.presse.i, $0.offset) }.map(\.element)
        Carte(titre: "Conseils pour vous", symbole: "lightbulb.fill", couleur: Teinte.attention) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(l.prefix(4), id: \.titre.t) { x in
                    let f = x.cle.s.map { Famille.de($0) }
                    Button { Modele.ici.page = f == nil ? .sang : .analyses } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Image(systemName: x.presse.i > 1 ? "exclamationmark.triangle.fill" : f?.symbole ?? "drop.fill").foregroundStyle((x.presse.i > 1 ? Teinte.mal : f?.couleur ?? Teinte.page(.sang)).vif).frame(width: 22)
                            Text(f == nil ? "Prise de sang : \(x.titre.t)" : x.titre.t).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 6)
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary).imageScale(.small)
                        }.padding(.vertical, 4).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}
