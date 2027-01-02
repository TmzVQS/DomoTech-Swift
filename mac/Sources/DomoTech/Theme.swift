import AppKit
import Charts
import SwiftUI

enum Teinte {
    static func deux(_ clair: UInt32, _ sombre: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { a in
            let c = a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? sombre : clair
            return NSColor(srgbRed: CGFloat(c >> 16 & 255) / 255, green: CGFloat(c >> 8 & 255) / 255, blue: CGFloat(c & 255) / 255, alpha: 1)
        })
    }
    static let fond = deux(0xf5f5f7, 0x1c1c1e)
    static let carte = deux(0xffffff, 0x2c2c2e)
    static let trait = deux(0xe3e3e8, 0x3f3f42)
    static let piste = deux(0xe8e8ed, 0x3a3a3c)
    static let bien = deux(0x1f8a3b, 0x30d158)
    static let attention = deux(0xc96a00, 0xff9f0a)
    static let mal = deux(0xd12c22, 0xff6961)

    /// Séries des graphiques : même ordre fixe que l'appli Rust (`look.rs`).
    static let series: [Color] = [deux(0x257de0, 0x338ced), deux(0xf47230, 0xe76624), deux(0x00b894, 0x00a888), deux(0xf2a600, 0xd28e05), deux(0xee7fac, 0xe24d8b), deux(0x008a17, 0x0aac23), deux(0x6a4ce2, 0x9887ef), deux(0xec4647, 0xeb6263)]
    static func serie(_ i: Int) -> Color { i < series.count ? series[max(0, i)] : deux(0xb4bac3, 0x5b616b) }

    static func page(_ p: Page) -> Color {
        switch p {
        case .accueil, .relier: return deux(0x007aff, 0x0a84ff)
        case .sante, .musique: return deux(0xff2d55, 0xff375f)
        case .sang: return deux(0xc8102e, 0xff5a5f)
        case .assistant: return deux(0x0a7ea4, 0x40c8e0)
        case .forme: return bien
        case .bouger: return bouge
        case .bienetre: return calme
        case .analyses: return deux(0x8944ab, 0xbf5af2)
        case .sport: return deux(0xf06a00, 0xff9f0a)
        case .repas: return deux(0x28a745, 0x30d158)
        case .calendrier: return deux(0x5856d6, 0x7d7aff)
        }
    }
    /// Couleur Calendrimoi (0xAARRGGBB).
    static func argb(_ c: Int) -> Color { let c = UInt32(truncatingIfNeeded: c) & 0xffffff; return deux(c, c) }

    static let bouger = deux(0xe5174f, 0xff375f), exercice = deux(0x3f9b0b, 0x92e82a), debout = deux(0x0a9fb5, 0x40cbe0)
    // Phases de sommeil (palette vérifiée pour les daltoniens, en clair et en sombre)
    static let profond = deux(0x4a3aa7, 0x7a6bf0), paradoxal = deux(0x1baf7a, 0x199e70), leger = deux(0x2a78d6, 0x3987e5), eveil = deux(0xeb6834, 0xd95926)
}

/// Familles de mesures, dans l'ordre et avec les couleurs de l'app Santé.
struct Famille: Identifiable, Hashable {
    let id, nom, symbole: String
    let couleur: Color
    /// Ce qu'on y trouve, en une phrase ; et les mesures à regarder d'abord.
    var phrase: String { Self.textes[id]?.0 ?? "" }
    var essentiel: [String] { Self.textes[id]?.1 ?? [] }
    private static let textes: [String: (String, [String])] = [
        "activite": ("Tout ce que vous bougez dans la journée, même sans faire de sport.", ["steps", "active_min", "active_kcal", "distance"]),
        "coeur": ("Comment votre cœur se comporte au repos, à l'effort et la nuit.", ["hr_resting", "hrv_sdnn", "systolic", "vo2max"]),
        "sommeil": ("Combien de temps vous dormez, et de quoi vos nuits sont faites.", ["sleep_total", "sleep_deep", "sleep_rem", "sleep_awake"]),
        "corps": ("Votre poids et ce qui le compose. Regardez la tendance, pas le chiffre du jour.", ["weight", "fat_ratio", "muscle_mass", "bmi"]),
        "vitaux": ("Respiration et température : elles bougent peu, et une hausse nette mérite attention.", ["resp_rate", "skin_temp", "body_temp"]),
        "mobilite": ("Votre façon de marcher : vitesse, équilibre et régularité.", ["walk_speed", "walk_steadiness", "step_length"]),
        "nutrition": ("Ce que vous mangez et buvez, d'après vos applis de repas.", ["energy_in", "protein", "fiber", "hydration"]),
        "bienetre": ("Lumière du jour, bruit, humeur et moments de calme.", ["mood", "r_energie", "r_stress", "daylight", "mindful_min", "headphone_noise"]),
        "micro": ("Les vitamines et minéraux de vos repas, si votre appli de repas les écrit dans Santé.", ["vit_d", "iron", "calcium", "magnesium"]),
        "symptomes": ("Ce que vous notez dans Santé quand quelque chose ne va pas.", ["s_headache", "s_fatigue"]),
        "cycle": ("Vos règles et les signes notés autour.", ["menstruation", "basal_temp"]),
    ]
    static let toutes = [
        Famille(id: "activite", nom: "Activité", symbole: "flame.fill", couleur: Teinte.deux(0xe8501a, 0xff7a45)),
        Famille(id: "coeur", nom: "Cœur", symbole: "heart.fill", couleur: Teinte.deux(0xe8274b, 0xff4f6d)),
        Famille(id: "sommeil", nom: "Sommeil", symbole: "bed.double.fill", couleur: Teinte.deux(0x5b4fd0, 0x8f86ff)),
        Famille(id: "corps", nom: "Mensurations", symbole: "figure.arms.open", couleur: Teinte.deux(0xa03fc4, 0xc977ea)),
        Famille(id: "vitaux", nom: "Signes vitaux", symbole: "waveform.path.ecg", couleur: Teinte.deux(0x0f8fa3, 0x3fc3d8)),
        Famille(id: "mobilite", nom: "Mobilité", symbole: "figure.walk.motion", couleur: Teinte.deux(0xb8730a, 0xf0a53a)),
        Famille(id: "nutrition", nom: "Nutrition", symbole: "carrot.fill", couleur: Teinte.deux(0x2f8f3a, 0x4cd05f)),
        Famille(id: "bienetre", nom: "Bien-être", symbole: "brain.head.profile", couleur: Teinte.deux(0x1580a8, 0x5cc3ea)),
        Famille(id: "micro", nom: "Vitamines et minéraux", symbole: "pills.circle.fill", couleur: Teinte.deux(0x5f8a1f, 0xa4d65e)),
        Famille(id: "symptomes", nom: "Symptômes", symbole: "bandage.fill", couleur: Teinte.deux(0xb5533c, 0xf08a70)),
        Famille(id: "cycle", nom: "Suivi du cycle", symbole: "circle.dotted", couleur: Teinte.deux(0xc93d78, 0xf778a8)),
    ]
    static func de(_ id: String) -> Famille { toutes.first { $0.id == id } ?? toutes[0] }
}

// ---------- Briques communes ----------

/// Lumière de la page : sa couleur en haut, qui s'efface vers le bas et passe sous la barre d'outils transparente.
struct FondPage: View {
    let couleur: Color
    @Environment(\.colorScheme) private var mode
    @Environment(\.accessibilityReduceTransparency) private var sobre
    var body: some View {
        ZStack(alignment: .top) {
            Teinte.fond
            if !sobre {
                let f = mode == .dark ? 0.40 : 0.24
                ZStack {
                    LinearGradient(stops: [.init(color: couleur.opacity(f), location: 0), .init(color: couleur.opacity(f * 0.38), location: 0.45), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                    RadialGradient(colors: [couleur.voisine(-0.09).opacity(f * 1.1), .clear], center: .init(x: 0.12, y: -0.1), startRadius: 0, endRadius: 620)
                    RadialGradient(colors: [couleur.voisine(0.08).opacity(f), .clear], center: .init(x: 0.95, y: 0), startRadius: 0, endRadius: 560)
                }.frame(height: 520).mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
            }
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}

extension Color {
    /// La même couleur, un peu plus loin sur le cercle des teintes, en clair comme en sombre.
    func voisine(_ d: CGFloat) -> Color {
        let n = NSColor(self)
        return Color(nsColor: NSColor(name: nil) { a in
            var r = n
            a.performAsCurrentDrawingAppearance { if let c = n.usingColorSpace(.sRGB) { r = NSColor(hue: (c.hueComponent + d + 1).truncatingRemainder(dividingBy: 1), saturation: c.saturationComponent, brightness: c.brightnessComponent, alpha: 1) } }
            return r
        })
    }
}

/// Carte cliquable : elle se soulève un peu au survol et s'enfonce au clic.
struct StyleCarte: ButtonStyle {
    @State private var survol = false
    @Environment(\.accessibilityReduceMotion) private var calme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(calme ? 1 : configuration.isPressed ? 0.985 : survol ? 1.012 : 1)
            .shadow(color: .black.opacity(survol ? 0.13 : 0), radius: 14, y: 6)
            .animation(.snappy(duration: 0.22), value: survol).animation(.snappy(duration: 0.15), value: configuration.isPressed)
            .onHover { survol = $0 }
    }
}
extension ButtonStyle where Self == StyleCarte { static var carte: StyleCarte { StyleCarte() } }

/// « ? » : une explication en français courant, à côté de ce qu'elle explique.
struct Explique: View {
    let titre, texte: String
    @State private var ouvert = false
    var body: some View {
        Button { ouvert = true } label: { Image(systemName: "questionmark.circle").foregroundStyle(.secondary) }.buttonStyle(.plain).help("Qu'est-ce que c'est ?").accessibilityLabel("Explication : \(titre)")
            .popover(isPresented: $ouvert, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 6) { Text(titre).font(.headline); Text(texte).fixedSize(horizontal: false, vertical: true) }.padding(16).frame(width: 330, alignment: .leading)
            }
    }
}

extension View {
    /// Boutons de la page : en verre à partir de macOS 26.
    @ViewBuilder func boutonVerre() -> some View { if #available(macOS 26, *) { buttonStyle(.glass) } else { buttonStyle(.bordered) } }
    /// Barre d'outils sans fond : la page se voit dessous, avec un fondu doux.
    @ViewBuilder func barreLegere() -> some View {
        if #available(macOS 26, *) { scrollEdgeEffectStyle(.soft, for: .top).toolbarBackgroundVisibility(.hidden, for: .windowToolbar) }
        else if #available(macOS 15, *) { toolbarBackgroundVisibility(.hidden, for: .windowToolbar) }
        else { self }
    }
    /// Fond d'une carte, avec un fin reflet sur le bord.
    func fondCarte(_ rayon: CGFloat = 22) -> some View {
        background(Teinte.carte.opacity(0.86), in: .rect(cornerRadius: rayon, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: rayon, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8).blendMode(.plusLighter).allowsHitTesting(false) }
    }
    /// Ce qui flotte au-dessus de la page : verre de macOS 26 et plus récent, matière translucide avant.
    @ViewBuilder func verre(_ rayon: CGFloat) -> some View {
        if #available(macOS 26, *) { glassEffect(.regular, in: .rect(cornerRadius: rayon)) }
        else { background(.regularMaterial, in: .rect(cornerRadius: rayon)).overlay { RoundedRectangle(cornerRadius: rayon).strokeBorder(Teinte.trait) }.shadow(radius: 8, y: 2) }
    }
}

extension Font {
    /// Grands chiffres, arrondis comme dans Santé et Forme.
    static let chiffre = Font.system(.title2, design: .rounded).weight(.semibold)
}

/// Page ouverte depuis une autre : retour, dans la barre d'outils.
struct PageOuverte: ViewModifier {
    var couleur: Color = Teinte.page(Modele.ici.page)
    let retour: () -> Void
    func body(content: Content) -> some View {
        content.frame(maxWidth: .infinity, maxHeight: .infinity).background { FondPage(couleur: couleur) }.navigationBarBackButtonHidden().toolbar {
            BoutonBarre()
            ToolbarItem(placement: .navigation) { Button(action: retour) { Label("Retour", systemImage: "chevron.backward") }.keyboardShortcut("[").help("Revenir (⌘[)") }
        }
    }
}

/// Afficher ou masquer la barre latérale.
struct BoutonBarre: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) { Button { Modele.ici.basculeBarre() } label: { Label("Barre latérale", systemImage: "sidebar.leading") }.help("Afficher ou masquer la barre latérale") }
    }
}

/// Choix de la période, dans la barre d'outils.
struct ChoixPeriode: ToolbarContent {
    @Binding var periode: String
    var jour = false
    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Picker("Période", selection: $periode) { if jour { Text("Jour").tag("day") }; Text("Semaine").tag("week"); Text("Mois").tag("month"); Text("Année").tag("year") }.pickerStyle(.segmented).labelsHidden().fixedSize()
        }
    }
}

struct Carte<C: View>: View {
    var titre: String?
    var symbole: String?
    var couleur: Color = .accentColor
    var note: String?
    /// Explication ouverte par le « ? » de l'en-tête.
    var aide: String?
    @ViewBuilder var contenu: C
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let titre {
                HStack(spacing: 6) {
                    if let symbole { Image(systemName: symbole).foregroundStyle(couleur) }
                    Text(titre).font(.headline).lineLimit(1)
                    if let aide { Explique(titre: titre, texte: aide) }
                    Spacer(minLength: 8)
                    if let note { Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                }
            }
            contenu
        }
        .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .fondCarte()
    }
}

/// Page qui défile, avec une largeur maximale confortable.
struct Defile<C: View>: View {
    @ViewBuilder var contenu: C
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                contenu
            }
                .padding(20).frame(maxWidth: 1280).frame(maxWidth: .infinity)
        }.barreLegere()
    }
}

/// Grille de cartes de même hauteur sur chaque rangée.
struct Grille<C: View>: View {
    var mini: CGFloat = 220
    @ViewBuilder var contenu: C
    var body: some View { LazyVGrid(columns: [GridItem(.adaptive(minimum: mini), spacing: 14, alignment: .top)], spacing: 14) { contenu } }
}

/// Grille qui évite une carte seule sur sa ligne : 4 cartes se rangent par 4 ou par 2, jamais 3 et 1.
struct GrilleEgale<C: View>: View {
    let n: Int
    var mini: CGFloat = 220
    @ViewBuilder var contenu: C
    @State private var large: CGFloat = 900
    private var colonnes: Int {
        let max = Swift.max(1, min(n, Int((large + 14) / (mini + 14)))), confort = Swift.max(1, min(n, Int((large + 14) / (mini + 74))))
        return (1...max).last { n % $0 == 0 && $0 >= min(2, confort) } ?? confort
    }
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: colonnes), spacing: 14) { contenu }
            .background { GeometryReader { g in Color.clear.onChange(of: g.size.width, initial: true) { _, v in large = v } } }
    }
}

extension View {
    /// Sans effet ici : le clavier du Mac a déjà ses chiffres.
    func clavierNombre() -> some View { self }
    func grandeFeuille() -> some View { frame(minWidth: 480, idealWidth: 560, minHeight: 520, idealHeight: 680) }
}

struct TitreGroupe: View {
    let t: String
    init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.title2.bold()).padding(.top, 10).accessibilityAddTraits(.isHeader) }
}

struct Vide<A: View>: View {
    let symbole, titre, texte: String
    @ViewBuilder var action: A
    var body: some View {
        ContentUnavailableView { Label(titre, systemImage: symbole) } description: { Text(texte).frame(maxWidth: 460) } actions: { action }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// « + 12 % », en couleur seulement si une hausse est bonne ou mauvaise.
struct Evolution: View {
    let v: Double
    var sens = 0
    var contre: String?
    var body: some View {
        let nul = abs(v) < 0.005
        let c: Color = nul || sens == 0 ? .secondary : (v > 0) == (sens > 0) ? Teinte.bien : Teinte.mal
        HStack(spacing: 3) {
            Image(systemName: nul ? "equal" : v > 0 ? "arrow.up.right" : "arrow.down.right").imageScale(.small)
            Text(nul ? "stable" : v >= 9.995 ? "× \(nombre(1 + v))" : "\(nombre(abs(v) * 100)) %")
            if let contre { Text(contre).foregroundStyle(Color.secondary) }
        }.font(.caption).foregroundStyle(c).lineLimit(1)
    }
}

/// Période affichée, sur toute la largeur : titre à gauche, flèches et retour à aujourd'hui à droite, comme dans Calendrier.
struct Navigation: View {
    let titre: String
    let dernier: Bool
    let bouge: (Int) -> Void
    var aujourdhui: (() -> Void)?
    var body: some View {
        HStack(spacing: 6) {
            Text(titre).font(.title.bold()).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            Button { bouge(-1) } label: { Image(systemName: "chevron.left") }.buttonBorderShape(.circle).help("Avant").accessibilityLabel("Période d'avant")
            if let aujourdhui { Button("Aujourd'hui", action: aujourdhui).buttonBorderShape(.capsule).keyboardShortcut("t").help("Revenir à aujourd'hui (⌘T)") }
            Button { bouge(1) } label: { Image(systemName: "chevron.right") }.buttonBorderShape(.circle).disabled(dernier).help("Après").accessibilityLabel("Période d'après")
        }.controlSize(.large).boutonVerre()
    }
}

extension View {
    /// Une page restée ouverte sur « aujourd'hui » passe au jour suivant à minuit ; celle ouverte sur un autre jour n'y bouge pas.
    func suitLeJour(_ jour: Binding<Date>) -> some View { onChange(of: Modele.ici.jour) { avant, neuf in if jour.wrappedValue == avant { jour.wrappedValue = neuf } } }
}

/// Date de la barre survolée dans un graphique de temps.
struct Survol: ViewModifier {
    @Binding var date: Date?
    func body(content: Content) -> some View {
        content.chartOverlay { p in
            GeometryReader { g in
                Rectangle().fill(.clear).contentShape(Rectangle()).onContinuousHover { e in
                    guard case .active(let ou) = e, let f = p.plotFrame else { date = nil; return }
                    let x = ou.x - g[f].origin.x
                    date = x >= 0 && x <= g[f].width ? p.value(atX: x) : nil
                }
            }
        }
    }
}

/// Bulle de survol.
struct Bulle: View {
    let titre: String
    var lignes: [String] = []
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titre).font(.caption).foregroundStyle(.secondary)
            ForEach(lignes, id: \.self) { Text($0).font(.callout.weight(.semibold)) }
        }
        .padding(.horizontal, 9).padding(.vertical, 6).background(Teinte.carte, in: .rect(cornerRadius: 8)).overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Teinte.trait) }
        .shadow(color: .black.opacity(0.12), radius: 4, y: 1).fixedSize()
    }
}

struct LignePaire: View {
    let nom, valeur: String
    var body: some View {
        HStack(alignment: .firstTextBaseline) { Text(nom).foregroundStyle(.secondary); Spacer(minLength: 12); Text(valeur).fontWeight(.medium).monospacedDigit() }
    }
}
