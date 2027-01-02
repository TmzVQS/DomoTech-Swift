import AppKit
import SwiftUI

@main
struct DomoTechApp: App {
    @NSApplicationDelegateAdaptor(Delegue.self) var delegue
    var body: some Scene {
        // La fenêtre est gérée par `Fenetre` ; cette scène ne sert qu'à avoir le menu normal (copier, coller, quitter…)
        Settings { EmptyView() }
            .commands {
                CommandGroup(replacing: .appSettings) { Button("Réglages…") { FenetreReglages.montre() }.keyboardShortcut(",") }
                CommandGroup(after: .appInfo) { Button("Rechercher les mises à jour…") { MiseAJour.ici.ouvre() } }
                CommandGroup(replacing: .newItem) { Button("Ajouter une sauvegarde…") { Fenetre.choisitFichiers() }.keyboardShortcut("o") }
                CommandGroup(replacing: .help) { Button("Page du projet") { NSWorkspace.shared.open(URL(string: "https://github.com/TmzVQS/DomoTech-Swift")!) } }
                CommandGroup(after: .newItem) { Button("Demander à l'iPhone") { Reveil.ici.demandeSante() }.keyboardShortcut("r") }
                CommandGroup(after: .sidebar) { Button("Afficher ou masquer la barre latérale") { Modele.ici.basculeBarre() }.keyboardShortcut("s", modifiers: [.command, .control]) }
                CommandMenu("Aller") {
                    ForEach(Array(Page.allCases.enumerated()), id: \.element) { i, p in
                        if i < 9 { Button(p.nom) { Fenetre.montre(p) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)"))) } else { Button(p.nom) { Fenetre.montre(p) } }
                    }
                }
            }
    }
}

final class Delegue: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private(set) static var icone: NSStatusItem?

    func applicationDidFinishLaunching(_ n: Notification) {
        #if DEBUG
        if let t = Essai.lit("THEME") { NSApp.appearance = NSAppearance(named: t == "sombre" ? .darkAqua : .aqua) }
        if let p = Essai.lit("PAGE").flatMap(Page.init) { Modele.ici.page = p }
        #endif
        // macOS met une nouvelle icône tout à gauche des autres, parfois sous l'encoche : la première fois, près de l'horloge.
        // Ensuite, sa place est celle choisie par la personne (⌘ + glisser).
        let place = "NSStatusItem Preferred Position DomoTech"
        if UserDefaults.standard.object(forKey: place) == nil { UserDefaults.standard.set(300, forKey: place) }
        let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        i.autosaveName = "DomoTech"
        i.isVisible = true
        i.button?.image = Self.maison
        i.button?.toolTip = "DomoTech"
        let m = NSMenu()
        m.delegate = self
        i.menu = m
        Self.icone = i
        Task { @MainActor in
            await Modele.ici.demarre()
            // Lancée avec la session : elle reste dans la barre des menus
            if !CommandLine.arguments.contains(where: { ["--cache", "--hidden"].contains($0) }) || Modele.ici.bloque != nil { Fenetre.montre() }
            #if DEBUG
            Essai.lance()
            #endif
        }
    }

    /// La maison au cœur de l'icône, d'une seule couleur : macOS l'adapte à la barre des menus.
    private static let maison: NSImage = {
        let i = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let m = NSBezierPath()
            m.move(to: NSPoint(x: 9, y: 16.2)); m.line(to: NSPoint(x: 16, y: 10.2)); m.line(to: NSPoint(x: 16, y: 2.6)); m.line(to: NSPoint(x: 2, y: 2.6)); m.line(to: NSPoint(x: 2, y: 10.2)); m.close()
            m.lineJoinStyle = .round
            m.lineWidth = 1.6
            NSColor.black.set()
            m.fill(); m.stroke()
            let c = NSBezierPath()
            c.move(to: NSPoint(x: 9, y: 4.2))
            c.curve(to: NSPoint(x: 5.2, y: 8.6), controlPoint1: NSPoint(x: 7.2, y: 5.6), controlPoint2: NSPoint(x: 5.2, y: 7))
            c.curve(to: NSPoint(x: 9, y: 9.6), controlPoint1: NSPoint(x: 5.2, y: 11), controlPoint2: NSPoint(x: 8.2, y: 11.4))
            c.curve(to: NSPoint(x: 12.8, y: 8.6), controlPoint1: NSPoint(x: 9.8, y: 11.4), controlPoint2: NSPoint(x: 12.8, y: 11))
            c.curve(to: NSPoint(x: 9, y: 4.2), controlPoint1: NSPoint(x: 12.8, y: 7), controlPoint2: NSPoint(x: 10.8, y: 5.6))
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            c.fill()
            return true
        }
        i.isTemplate = true
        i.accessibilityDescription = "DomoTech"
        return i
    }()

    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows f: Bool) -> Bool { MainActor.assumeIsolated { Fenetre.montre() }; return false }
    func application(_ a: NSApplication, open urls: [URL]) { Task { @MainActor in await Modele.ici.importe(urls) } }

    func menuNeedsUpdate(_ m: NSMenu) {
        MainActor.assumeIsolated {
            m.removeAllItems()
            let e = Modele.ici.etat
            let etat = NSMenuItem(title: Modele.ici.bloque != nil ? "En attente" : e.probleme.s ?? (e.recoit.s.map { "Réception : \($0)" } ?? "Prêt à recevoir"), action: nil, keyEquivalent: "")
            etat.isEnabled = false
            m.addItem(etat)
            m.addItem(.separator())
            if !e.sante.iphone.nul {
                let d = NSMenuItem(title: "Demander à l'iPhone", action: Reveil.ici.aPortee ? #selector(demande) : nil, keyEquivalent: "")
                d.target = self
                if !Reveil.ici.aPortee { d.toolTip = "L'iPhone n'est pas à portée de Bluetooth" }
                m.addItem(d)
                m.addItem(.separator())
            }
            for p in [Page.accueil, .bouger, .bienetre, .forme, .sante, .sport, .repas, .calendrier, .relier] {
                let i = NSMenuItem(title: p == .accueil ? "Ouvrir DomoTech" : p.nom, action: #selector(ouvre(_:)), keyEquivalent: "")
                i.target = self
                i.representedObject = p.rawValue
                m.addItem(i)
            }
            m.addItem(.separator())
            let v = e.maj.version.s
            let u = NSMenuItem(title: v.map { "Installer DomoTech \($0)…" } ?? "Rechercher les mises à jour…", action: #selector(miseAJour), keyEquivalent: "")
            u.target = self
            m.addItem(u)
            let g = NSMenuItem(title: "Réglages…", action: #selector(reglages), keyEquivalent: ",")
            g.target = self
            m.addItem(g)
            m.addItem(NSMenuItem(title: "Quitter DomoTech", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        }
    }
    @MainActor @objc private func miseAJour() { let v = Modele.ici.etat.maj; MiseAJour.ici.ouvre(connue: v.version.s == nil ? nil : v) }
    @MainActor @objc private func reglages() { FenetreReglages.montre() }
    @MainActor @objc private func demande() { Reveil.ici.demandeSante() }
    @MainActor @objc private func ouvre(_ i: NSMenuItem) { Fenetre.montre((i.representedObject as? String).flatMap(Page.init)) }
}

/// La fenêtre principale : créée à l'ouverture, détruite à la fermeture (l'appli ne garde alors que le moteur en mémoire).
@MainActor
enum Fenetre {
    private(set) static var fenetre: NSWindow?
    private static let garde = Garde()

    static func montre(_ p: Page? = nil) {
        if let p { Modele.ici.page = p }
        if fenetre == nil {
            let h = NSHostingController(rootView: Racine())
            h.sceneBridgingOptions = [.title, .toolbars]
            let f = NSWindow(contentViewController: h)
            f.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            f.title = "DomoTech"
            f.toolbarStyle = .unified
            // La lumière de la page passe sous la barre, sans bande ni trait
            f.titlebarAppearsTransparent = true
            f.titlebarSeparatorStyle = .none
            f.minSize = NSSize(width: 780, height: 560)
            f.setContentSize(NSSize(width: 1180, height: 780))
            f.center()
            #if DEBUG
            if Essai.lit("CAPTURE") == nil { f.setFrameAutosaveName("DomoTech") }
            #else
            f.setFrameAutosaveName("DomoTech")
            #endif
            f.isReleasedWhenClosed = false
            f.delegate = garde
            fenetre = f
        }
        NSApp.setActivationPolicy(.regular)
        Reveil.ici.ouvert()
        fenetre?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    static func choisitFichiers() {
        montre()
        let o = NSOpenPanel()
        o.allowsMultipleSelection = true
        o.message = "Choisissez des sauvegardes NutriFood, MéloDyx, Calendrimoi, Moni-vie ou Moni-sport."
        if o.runModal() == .OK { let l = o.urls; Task { await Modele.ici.importe(l) } }
    }

    private final class Garde: NSObject, NSWindowDelegate {
        func windowWillClose(_ n: Notification) {
            MainActor.assumeIsolated {
                fenetre?.contentViewController = nil
                fenetre = nil
                if !FenetreReglages.ouverte { NSApp.setActivationPolicy(.accessory) }
            }
        }
    }
}

/// Réglages : une fenêtre à part, avec ses onglets en haut, comme dans les applis d'Apple.
@MainActor
enum FenetreReglages {
    private static var fenetre: NSWindow?
    private static let garde = Garde()

    static func montre(_ onglet: Int? = nil) {
        if fenetre == nil {
            let t = NSTabViewController()
            t.tabStyle = .toolbar
            func ajoute(_ nom: String, _ symbole: String, _ v: some View) {
                let h = NSHostingController(rootView: v.frame(width: 580, height: 440).environment(\.locale, Locale(identifier: "fr_FR")))
                h.title = nom
                h.preferredContentSize = NSSize(width: 580, height: 440)
                let i = NSTabViewItem(viewController: h)
                i.label = nom
                i.image = NSImage(systemSymbolName: symbole, accessibilityDescription: nil)
                t.addTabViewItem(i)
            }
            ajoute("Général", "gearshape", ReglagesGeneral())
            ajoute("Affichage", "paintbrush", ReglagesAffichage())
            ajoute("Calendrier", "calendar", ReglagesCalendrier())
            ajoute("Vie privée", "hand.raised", ReglagesPrives())
            ajoute("Journal", "list.bullet.rectangle", Journal())
            let f = NSWindow(contentViewController: t)
            f.styleMask = [.titled, .closable]
            f.toolbarStyle = .preference
            f.isReleasedWhenClosed = false
            f.delegate = garde
            f.center()
            fenetre = f
        }
        if let onglet { (fenetre?.contentViewController as? NSTabViewController)?.selectedTabViewItemIndex = onglet }
        NSApp.setActivationPolicy(.regular)
        fenetre?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
    static var ouverte: Bool { fenetre != nil }

    private final class Garde: NSObject, NSWindowDelegate {
        func windowWillClose(_ n: Notification) {
            MainActor.assumeIsolated {
                fenetre?.contentViewController = nil
                fenetre = nil
                if Fenetre.fenetre == nil { NSApp.setActivationPolicy(.accessory) }
            }
        }
    }
}

struct Racine: View {
    @Bindable var m = Modele.ici
    @State private var survol = false

    var body: some View {
        Group {
            if let b = m.bloque { Bloque(texte: b) }
            else if !m.pret { Demarrage() }
            else { interieur }
        }
        .frame(minWidth: 780, minHeight: 520)
        .environment(\.locale, Locale(identifier: "fr_FR"))
        .environment(\.calendar, Jour.cal)
        .overlay(alignment: .bottom) { Bandeau() }
    }

    private var interieur: some View {
        NavigationSplitView(columnVisibility: $m.barre) {
            List(selection: Binding(get: { m.page }, set: { if let p = $0 { m.page = p } })) {
                Section { ligne(.accueil); ligne(.calendrier); ligne(.assistant) }
                Section("Prendre soin de moi") { ligne(.bouger); ligne(.bienetre); ligne(.forme) }
                Section("Mes mesures") { ligne(.sante); ligne(.analyses); ligne(.sport); ligne(.repas); ligne(.sang) }
                Section("Mes écoutes") { ligne(.musique) }
                Section("Appareils") { ligne(.relier) }
            }
            .frame(minWidth: 190).navigationSplitViewColumnWidth(min: 190, ideal: 205, max: 260)
            .safeAreaInset(edge: .bottom) { pied }
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Group {
                switch m.page {
                case .accueil: Accueil()
                case .analyses: Analyses()
                case .forme: Forme()
                case .bouger: Bouger()
                case .bienetre: BienEtre()
                case .sante: Sante()
                case .sang: Sang()
                case .assistant: Assistant()
                case .sport: Sport()
                case .repas: Repas()
                case .musique: Rapport(source: "melodyx", appli: "MéloDyx").id("musique")
                case .calendrier: Calendrier()
                case .relier: Relier()
                }
            }
            .background { FondPage(couleur: Teinte.page(m.page)) }
            .toolbar { BoutonBarre() }
            .toolbar { ToolbarItem(placement: .primaryAction) { if !m.etat.sante.iphone.nul && [.accueil, .bouger, .bienetre, .analyses, .forme, .sante, .sport, .repas].contains(m.page) { BoutonDemande() } } }
        }
        .dropDestination(for: URL.self) { l, _ in Task { await m.importe(l) }; return true } isTargeted: { survol = $0 }
        .overlay { if survol { RoundedRectangle(cornerRadius: 12).strokeBorder(.tint, lineWidth: 3).padding(6).allowsHitTesting(false) } }
    }

    private func ligne(_ p: Page) -> some View {
        Label(p.nom, systemImage: p.symbole).listItemTint(.fixed(Teinte.page(p))).tag(p)
    }

    private var pied: some View {
        HStack(spacing: 6) {
            Image(systemName: m.etat.probleme.s == nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill").foregroundStyle((m.etat.probleme.s == nil ? Teinte.bien : Teinte.attention).vif)
            Text(m.etat.probleme.s ?? (m.etat.recoit.s.map { "Réception : \($0)" } ?? "Prêt à recevoir")).lineLimit(2)
            Spacer(minLength: 0)
            Button { FenetreReglages.montre() } label: { Image(systemName: "gearshape").font(.body) }.buttonStyle(.plain).help("Réglages (⌘,)").accessibilityLabel("Réglages")
        }
        .font(.caption).foregroundStyle(.secondary).padding(14)
    }
}

/// Le moteur lit la clé de la santé dans le trousseau : macOS peut demander l'accord de la personne (après une mise à jour).
private struct Demarrage: View {
    @State private var long = false
    var body: some View {
        VStack(spacing: 14) {
            ProgressView("Démarrage…")
            if long { Text("macOS demande peut-être l'accès au trousseau, où sont rangés la clé de vos données de santé et vos mots de passe de sauvegarde. Entrez le mot de passe du Mac et choisissez « Toujours autoriser » : les prochaines mises à jour ne vous le demanderont plus.").foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 440) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { try? await Task.sleep(for: .seconds(3)); long = true }
    }
}

private struct Bloque: View {
    let texte: String
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "heart.slash").font(.system(size: 44)).foregroundStyle(.secondary)
            Text(texte).multilineTextAlignment(.center).frame(maxWidth: 460)
            Button("Réessayer") { Task { await Modele.ici.demarre() } }.buttonStyle(.borderedProminent)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct Bandeau: View {
    @Bindable var m = Modele.ici
    var body: some View {
        if let t = m.message {
            HStack(spacing: 10) {
                Text(t).fixedSize(horizontal: false, vertical: true)
                Button { m.message = nil } label: { Image(systemName: "xmark") }.buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Fermer")
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .verre(18).frame(maxWidth: 560).padding(18)
            .task(id: t) { try? await Task.sleep(for: .seconds(6)); if !Task.isCancelled { m.message = nil } }
        }
    }
}

#if DEBUG
/// Aides aux essais (version de développement seulement) : variables ENTREPOT_…
@MainActor
enum Essai {
    nonisolated static func lit(_ k: String) -> String? { ProcessInfo.processInfo.environment["ENTREPOT_" + k] }

    /// Heure de lancement du processus (ms).
    static var debut: Int {
        var i = kinfo_proc(), n = MemoryLayout<kinfo_proc>.stride, m: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        sysctl(&m, 4, &i, &n, nil, 0)
        let t = i.kp_proc.p_starttime
        return Int(t.tv_sec) * 1000 + Int(t.tv_usec) / 1000
    }

    static func lance() {
        if let t = lit("TAILLE")?.split(separator: "x").compactMap({ Double($0) }), t.count == 2 { Fenetre.fenetre?.setContentSize(NSSize(width: t[0], height: t[1])) }
        if lit("PAUSE") != nil {
            Rappels.pause(60)
            let t = Date(timeIntervalSince1970: 1_800_000_000), d = { (i: Double, depuis: Double?, h: Int, silence: Double, occupe: Bool) in Pause.decide(immobile: i, depuis: depuis.map { t.addingTimeInterval(-$0) }, maintenant: t, minutes: 60, heure: h, silence: t.addingTimeInterval(silence), occupe: { occupe }) }
            print("pause", d(10, 3700, 10, -1, false) == .propose, d(10, 3000, 10, -1, false) != .propose, d(400, 3700, 10, -1, false) == .absent, d(10, 3700, 23, -1, false) != .propose, d(10, 3700, 10, 60, false) != .propose, d(10, 3700, 10, -1, true) != .propose, d(20, nil, 10, -1, false) == .compte(t.addingTimeInterval(-20)))
        }
        if let r = lit("REGLAGES").flatMap(Int.init) { FenetreReglages.montre(r) }
        // Jumelage accepté tout seul (essais avec le simulateur) ; le code est écrit pour être comparé
        if lit("JUMELAGE") != nil {
            Task {
                await Modele.ici.fait("iphone.ouvre")
                while true {
                    try? await Task.sleep(for: .milliseconds(500))
                    if let c = try? await Moteur.appel("etat").jumelage.code.s { print("CODE \(c)"); fflush(stdout); await Modele.ici.fait("iphone.repond", ["oui": true]); break }
                }
            }
        }
        Task {
            for _ in 0..<3 {
                try? await Task.sleep(for: .seconds(1.2))
                let i = Delegue.icone, f = i?.button?.window
                print("icone visible", i?.isVisible as Any, "image", i?.button?.image as Any, "fenetre", f?.frame as Any, f?.isVisible as Any, f?.occlusionState.contains(.visible) as Any, f?.screen?.frame as Any)
                fflush(stdout)
            }
        }
        print("ouverte en", Int(Date().timeIntervalSince1970 * 1000) - debut, "ms"); fflush(stdout)
        if lit("MAJ") != nil { Task { try? await Task.sleep(for: .seconds(5)); print("maj", await Modele.ici.fait("maj.installe") as Any, Modele.ici.message as Any); fflush(stdout) } }
        if let v = lit("MAJVUE") { MiseAJour.ici.ouvre(); if v == "installe" { Task { try? await Task.sleep(for: .seconds(4)); if case .disponible(let x) = MiseAJour.ici.etat { MiseAJour.ici.installe(x) } } } }
        // Croix rouge (« croix ») ou ⌘W (« w »), puis réouverture : l'appli doit rester là
        if let c = lit("FERME") {
            Task {
                try? await Task.sleep(for: .seconds(2))
                if c == "w" {
                    let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: Fenetre.fenetre?.windowNumber ?? 0, context: nil, characters: "w", charactersIgnoringModifiers: "w", isARepeat: false, keyCode: 13)!
                    print("⌘W pris par le menu :", NSApp.mainMenu?.performKeyEquivalent(with: e) as Any)
                } else { Fenetre.fenetre?.performClose(nil) }
                try? await Task.sleep(for: .seconds(2))
                print("fermée :", Fenetre.fenetre == nil, "icône :", Delegue.icone?.isVisible as Any, "moteur :", (try? await Moteur.appel("etat").version.t) as Any)
                Fenetre.montre()
                print("rouverte :", Fenetre.fenetre?.isVisible as Any); fflush(stdout)
                if let t = Delegue.icone?.button?.image?.tiffRepresentation, let f = lit("CAPTURE") { try? t.write(to: URL(fileURLWithPath: f + ".tiff")) }
            }
        }
        // ENTREPOT_CLIC="x,y[,rang]" : un vrai clic dans la fenêtre (depuis le coin en haut à gauche) ; si un menu s'ouvre, écrit ses choix et prend celui du rang donné
        if let c = lit("CLIC")?.split(separator: ",").compactMap({ Double($0) }), c.count >= 2 {
            NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { n in
                MainActor.assumeIsolated {
                    guard let m = n.object as? NSMenu else { return }
                    RunLoop.main.add(Timer(timeInterval: 0.4, repeats: false) { _ in MainActor.assumeIsolated {
                        print("menu", m.items.map { ($0.state == .on ? "✓" : "") + $0.title }); fflush(stdout)
                        m.cancelTracking(); if c.count > 2 { m.performActionForItem(at: Int(c[2])) }
                    } }, forMode: .common)
                }
            }
            Task {
                try? await Task.sleep(for: .seconds(3))
                guard let w = Fenetre.fenetre else { return }
                let p = NSPoint(x: c[0], y: w.frame.height - c[1]), avant = Modele.ici.page
                for (i, t) in [NSEvent.EventType.leftMouseDown, .leftMouseUp].enumerated() { if let e = NSEvent.mouseEvent(with: t, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime + Double(i) * 0.05, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(e, atStart: false) } }
                try? await Task.sleep(for: .seconds(1.5))
                print("clic : page", avant, "→", Modele.ici.page, "affichages", CarteVisuelle.allCases.map { Visuels.ici.de($0) }); fflush(stdout)
            }
        }
        guard let f = lit("CAPTURE") else { return }
        Task {
            if let s = lit("ATTENTE").flatMap(Double.init) { try? await Task.sleep(for: .seconds(s)) } else { try? await Task.sleep(for: .seconds(4)) }
            if lit("BARRE") != nil { Modele.ici.basculeBarre(); try? await Task.sleep(for: .seconds(4)); func l(_ v: NSView) { if let s = v as? NSSplitView { print("volets", s.arrangedSubviews.map { "\($0.frame) \($0.isHidden)" }) }; v.subviews.forEach(l) }; Fenetre.fenetre?.contentView.map(l) }
            print("barre", Fenetre.fenetre?.toolbar?.items.map(\.itemIdentifier.rawValue) ?? ["aucune"], "fenetre", Fenetre.fenetre?.windowNumber ?? 0)
            fflush(stdout)
            let bulle = lit("REGLAGES") != nil || lit("PHRASE") != nil || lit("PAUSE") != nil ? NSApp.windows.last { $0.isVisible && $0 != Fenetre.fenetre && $0.frame.width > 200 } : nil
            if let v = (bulle ?? Fenetre.fenetre?.attachedSheet ?? Fenetre.fenetre)?.contentView?.superview ?? Fenetre.fenetre?.contentView, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                v.cacheDisplay(in: v.bounds, to: r)
                try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: f))
            }
            exit(0)
        }
    }
}
#endif
