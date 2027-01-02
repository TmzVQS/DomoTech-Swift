import SwiftUI

/// Une page de « Prendre soin de moi » : lit le moteur, et se relit toutes les dix minutes (le conseil suit l'heure).
struct PageSoin<C: View>: View {
    let titre, quoi: String
    /// Le ressenti et la respiration servent même avant la première mesure.
    var toujours = false
    @ViewBuilder let contenu: (J) -> C
    @Bindable private var m = Modele.ici
    @State private var r = J()
    var body: some View {
        Group {
            if r.nul && m.etat.sante.ouvert.b { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
            else if r.nul || m.etat.sante.vide.b && !toujours { SansSante(quoi: quoi) }
            else { Defile { Fraicheur(); contenu(r) } }
        }
        .navigationTitle(titre)
        .task(id: m.vSante) { repeat { if let x = await Moteur.page("bienetre") { r = x } } while (try? await Task.sleep(for: .seconds(600))) != nil }
    }
}

struct Bouger: View {
    var body: some View {
        PageSoin(titre: "Bouger", quoi: "quoi faire chaque jour") { r in
            CarteJournee(j: r.journee)
            if !r.vie.reserve.nul { CarteReserve(r: r.vie.reserve) }
            if !r.objectif.nul { CarteObjectif(o: r.objectif) }
            Deux { CarteBilanSemaine(s: r.semaine) } b: { if !r.calmes.nul { CarteCalmes(c: r.calmes) }; CartePause() }
            Text(mentionConseils).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct BienEtre: View {
    var body: some View {
        PageSoin(titre: "Bien-être", quoi: "ce qui vous fait du bien", toujours: true) { r in
            let b = r.bien
            if let t = b.soutien.s { CarteSoutien(texte: t) }
            let vide = (b.aujourdhui.l + b.avant.l).isEmpty
            Deux { CarteRessenti(marques: b.marques.textes); if !vide { CarteRespire(pourquoi: b.respire.s) } } b: { if vide { CarteRespire(pourquoi: b.respire.s) } else { CarteMoments(b: b) } }
            if !r.vie.tension.nul { CarteTension(t: r.vie.tension) }
            TitreGroupe("Ce qui vous réussit")
            ExpliqueLiens(b: b)
            if b.reussit.l.isEmpty { Carte { Label("Rien d'assez net pour l'instant. Il faut au moins 40 jours avec les deux mesures, et un lien qui ne puisse pas être dû au hasard.", systemImage: "point.3.connected.trianglepath.dotted").foregroundStyle(.secondary) } }
            else { Grille(mini: 380) { ForEach(b.reussit.l, id: \.titre.t) { CarteLien(l: $0) } } }
            if !b.pese.l.isEmpty { TitreGroupe("Ce qui vous pèse"); Grille(mini: 380) { ForEach(b.pese.l, id: \.titre.t) { CarteLien(l: $0) } } }
            Text(mentionConseils).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Le carnet de musculation, ouvert depuis Sport.
struct Muscu: View {
    @State private var r = J()
    var body: some View {
        Defile { if r.nul { ProgressView().frame(maxWidth: .infinity) } else { ContenuMuscu(r: r) } }.navigationTitle("Musculation")
            .task(id: Modele.ici.vSante) { if let x = await Moteur.page("muscu") { r = x } }
    }
}

/// Une carte tirée de la page « vie », pour les autres pages.
struct CarteVie<C: View>: View {
    @ViewBuilder let contenu: (J) -> C
    @State private var r = J()
    // Une pile, même vide, existe à l'écran : un groupe vide ne lancerait jamais la lecture
    var body: some View { VStack(spacing: 0) { contenu(r) }.task(id: Modele.ici.vSante) { if let x = await Moteur.page("bienetre") { r = x.vie } } }
}

/// Deux colonnes, chacune à sa hauteur ; l'une sous l'autre quand la fenêtre est étroite.
private struct Deux<A: View, B: View>: View {
    @ViewBuilder let a: A
    @ViewBuilder let b: B
    @State private var large: CGFloat = 900
    var body: some View {
        let l = large >= 740 ? AnyLayout(HStackLayout(alignment: .top, spacing: 14)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
        l { VStack(spacing: 14) { a }.fixedSize(horizontal: false, vertical: true); VStack(spacing: 14) { b }.fixedSize(horizontal: false, vertical: true) }
            .frame(maxWidth: .infinity).background { GeometryReader { g in Color.clear.onChange(of: g.size.width, initial: true) { _, v in large = v } } }
    }
}

extension View {
    /// Le Mac ne s'endort pas pendant la respiration guidée.
    func ecranAllume(_ oui: Bool) -> some View { modifier(EcranAllume(oui: oui)) }
}
private struct EcranAllume: ViewModifier {
    let oui: Bool
    @State private var jeton: NSObjectProtocol?
    func body(content: Content) -> some View {
        content.onChange(of: oui, initial: true) { _, v in
            if v, jeton == nil { jeton = ProcessInfo.processInfo.beginActivity(options: [.idleDisplaySleepDisabled, .userInitiated], reason: "Respiration guidée") } else if !v { rend() }
        }.onDisappear { rend() }
    }
    private func rend() { if let j = jeton { ProcessInfo.processInfo.endActivity(j); jeton = nil } }
}
