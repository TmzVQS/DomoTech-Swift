import AppKit
import CryptoKit
import PDFKit
import Vision

/// Lit un compte rendu (PDF, photo ou scan) entièrement sur ce Mac. Le texte d'un PDF est repris tel quel, avec sa place dans la page ;
/// la reconnaissance de texte de macOS ne sert qu'aux images. Le moteur remet ensuite le tableau en lignes et cherche les résultats.
enum Lecteur {
    struct Lu { let id: String; let pages: [[[Any]]]; let image: Bool }
    struct Protege: Error { let essaye: Bool }

    static let extensions: Set<String> = ["pdf", "jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "webp"]
    static let tailleMax = 40 * 1024 * 1024

    static func empreinte(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }

    static func lit(_ d: Data, id: String, motDePasse: String? = nil) throws -> Lu {
        guard d.prefix(1024).range(of: Data("%PDF-".utf8)) != nil else {
            guard let s = CGImageSourceCreateWithData(d as CFData, nil), let i = image(s) else { throw Erreur("ce n'est ni un PDF ni une photo lisible") }
            return Lu(id: id, pages: [try reconnait(i)], image: true)
        }
        guard let doc = PDFDocument(data: d) else { throw Erreur("ce PDF est abîmé") }
        if doc.isLocked { guard let m = motDePasse, doc.unlock(withPassword: m) else { throw Protege(essaye: motDePasse != nil) } }
        let pages = (0..<min(30, doc.pageCount)).compactMap { doc.page(at: $0) }
        let texte = pages.map(morceaux)
        // Une vraie page de résultats a des centaines de lettres ; un scan n'en a (presque) aucune
        if texte.joined().reduce(0, { $0 + (($1[0] as? String)?.count ?? 0) }) >= 80 { return Lu(id: id, pages: texte, image: false) }
        return Lu(id: id, pages: try pages.prefix(10).compactMap(dessine).map(reconnait), image: true)
    }

    /// Chaque mot de la page et sa place : [texte, x, bas, largeur, hauteur], `y` vers le bas. (Pas `characterBounds` : ses rangs
    /// ne comptent pas les retours à la ligne de `string`, et se décalent à chaque ligne.)
    private static func morceaux(_ p: PDFPage) -> [[Any]] {
        guard let t = p.string as NSString? else { return [] }
        let tr = p.transform(for: .cropBox)
        let haut = p.bounds(for: .cropBox).applying(tr).height
        var out: [[Any]] = []
        mots.enumerateMatches(in: t as String, range: NSRange(location: 0, length: min(t.length, 40_000))) { m, _, _ in
            guard let m, let r = p.selection(for: m.range)?.bounds(for: p).applying(tr), r.width > 0, r.height > 0 else { return }
            // Texte écrit de travers (mention dans la marge, filigrane)
            if m.range.length > 2, r.height > r.width * 1.6 { return }
            out.append([t.substring(with: m.range), r.minX, haut - r.minY, r.width, r.height])
        }
        return out
    }
    private static let mots = try! NSRegularExpression(pattern: "\\S+")

    /// Page scannée, à environ 300 points par pouce : en dessous, les petits caractères sont mal lus.
    private static func dessine(_ p: PDFPage) -> CGImage? {
        let b = p.bounds(for: .cropBox).applying(p.transform(for: .cropBox))
        let k = min(4.2, 3500 / max(b.width, b.height))
        guard b.width > 1, b.height > 1, let c = CGContext(data: nil, width: Int(b.width * k), height: Int(b.height * k), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.setFillColor(.white)
        c.fill(CGRect(x: 0, y: 0, width: c.width, height: c.height))
        c.scaleBy(x: k, y: k)
        p.draw(with: .cropBox, to: c)
        return c.makeImage()
    }

    /// Photo remise à l'endroit, à une taille raisonnable.
    private static func image(_ s: CGImageSource) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 4000] as CFDictionary)
    }

    private static func reconnait(_ i: CGImage) throws -> [[Any]] {
        let r = VNRecognizeTextRequest()
        r.recognitionLevel = .accurate
        r.recognitionLanguages = ["fr-FR"]
        // Des nombres et des unités, pas des phrases : aucun « mot probable » à la place de ce qui est écrit
        r.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: i).perform([r])
        let w = CGFloat(i.width), h = CGFloat(i.height)
        let l = (r.results ?? []).compactMap { o in o.topCandidates(1).first.map { (o, $0.string) } }
        // Photo prise un peu de travers : la page est redressée avec la pente de ses lignes les plus longues
        let pentes = l.map(\.0).filter { ($0.bottomRight.x - $0.bottomLeft.x) * w > 8 * ($0.topLeft.y - $0.bottomLeft.y) * h }
            .map { atan2(($0.bottomRight.y - $0.bottomLeft.y) * h, ($0.bottomRight.x - $0.bottomLeft.x) * w) }.sorted()
        let a = pentes.isEmpty ? 0 : -pentes[pentes.count / 2]
        return l.map { o, t in
            func p(_ q: CGPoint) -> CGPoint { let x = q.x * w, y = q.y * h; return CGPoint(x: x * cos(a) - y * sin(a), y: x * sin(a) + y * cos(a)) }
            let g = p(o.bottomLeft), d = p(o.bottomRight), haut = p(o.topLeft)
            return [t, g.x, -g.y, max(1, d.x - g.x), max(1, haut.y - g.y)]
        }
    }
}

/// Dossier des comptes rendus : chaque nouveau document est lu dès qu'il arrive. Les documents ne sont ni modifiés, ni déplacés.
@MainActor @Observable
final class DossierSang {
    static let ici = DossierSang()

    struct Souci: Identifiable { let url: URL; let texte: String; let protege: Bool; var id: String { url.path } }
    private(set) var dossier: URL?
    private(set) var enCours = 0
    private(set) var soucis: [Souci] = []
    /// Où se trouve chaque document lu, pour le montrer.
    private(set) var ou: [String: URL] = [:]
    var choisi: Bool { UserDefaults.standard.string(forKey: "dossierSang") != nil }

    @ObservationIgnored private var guet: DispatchSourceFileSystemObject?
    @ObservationIgnored private var vus: [String: (Date, Int, String)] = [:]
    @ObservationIgnored private var tache: Task<Void, Never>?
    @ObservationIgnored private var encore = false

    func demarre() async {
        var d = UserDefaults.standard.string(forKey: "dossierSang").map { URL(fileURLWithPath: $0) }
        // Dossier choisi mais absent (disque débranché) : on le dit, sans se rabattre ailleurs en silence
        if d == nil, let p = try? await Moteur.appel("sang.dossier").s { d = URL(fileURLWithPath: p) }
        guard let d else { return }
        if d != dossier { dossier = d; soucis = []; surveille(d) }
        await scrute()
    }

    func choisit(_ u: URL?) async {
        UserDefaults.standard.set(u?.path, forKey: "dossierSang")
        await demarre()
    }

    private func surveille(_ d: URL) {
        guet?.cancel()
        let f = open(d.path, O_EVTONLY)
        guard f >= 0 else { guet = nil; return }
        let s = DispatchSource.makeFileSystemObjectSource(fileDescriptor: f, eventMask: [.write, .rename, .delete], queue: .main)
        s.setEventHandler { Task { @MainActor in try? await Task.sleep(for: .seconds(1)); await DossierSang.ici.scrute() } }
        s.setCancelHandler { close(f) }
        s.resume()
        guet = s
    }

    /// Lit les documents pas encore connus. Un seul passage à la fois ; un évènement pendant la lecture en relance un.
    func scrute() async {
        if let t = tache { encore = true; await t.value; return }
        let t = Task { repeat { encore = false; await passe() } while encore }
        tache = t
        await t.value
        tache = nil
    }

    private func passe() async {
        guard let d = dossier else { return }
        let fichiers = await Task.detached { Self.liste(d) }.value
        guard let connus = try? await Moteur.appel("sang.connus").textes else { return }
        var deja = Set(connus), restent: [Souci] = [], ajoutes = 0, averifier = 0
        defer { enCours = 0 }
        for f in fichiers {
            // En cours de copie : relu dans un instant
            if -f.date.timeIntervalSinceNow < 1.5 { Task { try? await Task.sleep(for: .seconds(2)); await scrute() }; continue }
            if let v = vus[f.url.path], v.0 == f.date, v.1 == f.taille {
                ou[v.2] = f.url
                if deja.contains(v.2) { continue }
                if let s = soucis.first(where: { $0.url == f.url }) { restent.append(s); continue }
            }
            enCours += 1
            do {
                let (id, lu) = try await Task.detached(priority: .userInitiated) { [deja] () throws -> (String, Lecteur.Lu?) in
                    if f.taille > Lecteur.tailleMax { throw Erreur("il est trop gros") }
                    let b = try Data(contentsOf: f.url), id = Lecteur.empreinte(b)
                    return (id, deja.contains(id) ? nil : try Lecteur.lit(b, id: id))
                }.value
                vus[f.url.path] = (f.date, f.taille, id)
                ou[id] = f.url
                guard let lu else { continue }
                switch try await envoie(lu, f.url) { case "ajoutee": ajoutes += 1; case "averifier": averifier += 1; default: break }
                deja.insert(id)
            } catch let e as Lecteur.Protege {
                vus[f.url.path] = (f.date, f.taille, "")
                restent.append(Souci(url: f.url, texte: e.essaye ? "mot de passe incorrect" : "protégé par un mot de passe (souvent la date de naissance)", protege: true))
            } catch {
                vus[f.url.path] = (f.date, f.taille, "")
                restent.append(Souci(url: f.url, texte: error.localizedDescription, protege: false))
            }
        }
        soucis = restent
        if averifier > 0 { Modele.ici.message = averifier > 1 ? "\(averifier) prises de sang lues : vérifiez-les pour les ajouter." : "Prise de sang lue : vérifiez-la pour l'ajouter." }
        else if ajoutes > 0 { Modele.ici.message = ajoutes > 1 ? "\(ajoutes) prises de sang ajoutées." : "Prise de sang ajoutée." }
    }

    private func envoie(_ l: Lecteur.Lu, _ u: URL) async throws -> String { try await Moteur.appel("sang.lit", ["id": l.id, "fichier": u.lastPathComponent, "pages": l.pages, "image": l.image]).t }

    /// Ouvre un PDF protégé. Le mot de passe n'est gardé nulle part. Renvoie l'erreur à montrer.
    func ouvre(_ s: Souci, _ mdp: String) async -> String? {
        do {
            let lu = try await Task.detached { let b = try Data(contentsOf: s.url); return try Lecteur.lit(b, id: Lecteur.empreinte(b), motDePasse: mdp) }.value
            let r = try await envoie(lu, s.url)
            ou[lu.id] = s.url
            if let v = vus[s.url.path] { vus[s.url.path] = (v.0, v.1, lu.id) }
            soucis.removeAll { $0.id == s.id }
            if r == "autre" { Modele.ici.message = "Aucun résultat d'analyse trouvé dans ce document." }
            return nil
        } catch is Lecteur.Protege { return "Mot de passe incorrect." } catch { return error.localizedDescription }
    }

    /// Copie des documents choisis ou déposés dans le dossier, puis les lit.
    func ajoute(_ l: [URL]) async {
        guard let d = dossier else { return }
        let fm = FileManager.default
        for u in l where u.deletingLastPathComponent().standardizedFileURL != d.standardizedFileURL {
            var vers = d.appendingPathComponent(u.lastPathComponent), n = 2
            if let a = try? Data(contentsOf: u), let b = try? Data(contentsOf: vers), a == b { continue }
            while fm.fileExists(atPath: vers.path) { vers = d.appendingPathComponent("\(u.deletingPathExtension().lastPathComponent) \(n).\(u.pathExtension)"); n += 1 }
            do {
                try fm.copyItem(at: u, to: vers)
                // Une copie garde l'ancienne date : ce document est complet, il est lu tout de suite
                try? fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -5)], ofItemAtPath: vers.path)
            } catch { Modele.ici.message = "« \(u.lastPathComponent) » n'a pas pu être copié : \(error.localizedDescription)" }
        }
        await scrute()
    }

    func relit() async {
        _ = try? await Moteur.appel("sang.relit")
        vus = [:]; soucis = []
        await scrute()
    }

    nonisolated private struct Fichier: Sendable { let url: URL; let date: Date; let taille: Int }
    /// PDF et photos du dossier, sous-dossiers compris.
    nonisolated private static func liste(_ d: URL) -> [Fichier] {
        let cles: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]
        guard let e = FileManager.default.enumerator(at: d, includingPropertiesForKeys: cles, options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var out: [Fichier] = []
        for case let u as URL in e {
            if e.level > 4 { e.skipDescendants(); continue }
            guard Lecteur.extensions.contains(u.pathExtension.lowercased()), let v = try? u.resourceValues(forKeys: Set(cles)), v.isRegularFile == true else { continue }
            out.append(Fichier(url: u, date: v.contentModificationDate ?? .distantPast, taille: v.fileSize ?? 0))
            if out.count >= 1000 { break }
        }
        // Les PDF d'abord : la première lecture d'une image demande à macOS de préparer son modèle (jusqu'à une minute)
        func pdf(_ f: Fichier) -> Int { f.url.pathExtension.lowercased() == "pdf" ? 0 : 1 }
        return out.sorted { (pdf($0), $0.url.path) < (pdf($1), $1.url.path) }
    }
}
