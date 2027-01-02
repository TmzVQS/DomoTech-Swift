//! Moteur de l'appli Mac en Swift. Trois fonctions C : démarrer, appeler (JSON → JSON), libérer une réponse.
//! Tout le reste (réception, sauvegardes, statistiques, calendrier) vient de `bureau/`, partagé avec l'appli Rust.

pub mod bienetre;
pub mod cal;
pub mod export;
pub mod forme;
pub mod ia;
pub mod iphone;
pub mod maj;
pub mod mesures;
pub mod muscu;
pub mod analyse;
pub mod conseils;
pub mod repas;
pub mod sang;
pub mod sante;
pub mod sport;
pub mod tableau;
pub mod vie;

use anyhow::{anyhow, bail, Context, Result};
use entrepot::pairing::{pairing_uri, Identity};
use entrepot::state::Shared;
use entrepot::stats::Period;
use entrepot::store::{Source, Store};
use entrepot::{datasets, services, system};
use serde_json::{json, Value};
use std::ffi::{c_char, CStr, CString};
use std::path::PathBuf;
use std::sync::{Arc, Mutex, OnceLock, RwLock};
use std::time::Duration;

type Rappel = extern "C" fn(*const c_char);

struct Moteur {
    store: Store,
    shared: Arc<Shared>,
    identite: Mutex<Identity>,
    fichier: PathBuf,
    jeton: Arc<RwLock<String>>,
    reveil: Arc<RwLock<Option<String>>>,
    port: u16,
    config: PathBuf,
    iphone: iphone::Ctx,
    agenda: cal::Agenda,
    recoit_iphone: Arc<Mutex<bool>>,
    erreur_iphone: Arc<Mutex<Option<String>>>,
    veille: Mutex<Option<notify::RecommendedWatcher>>,
    maj: Mutex<Option<Value>>,
    _rt: tokio::runtime::Runtime,
    _mdns: Option<mdns_sd::ServiceDaemon>,
    evenement: Arc<dyn Fn(Value) + Send + Sync>,
}

static MOTEUR: OnceLock<Moteur> = OnceLock::new();

fn demarre(rappel: Rappel) -> Result<Value> {
    if MOTEUR.get().is_some() { return Ok(json!({ "ok": true })); }
    system::clean_after_update();
    // Signée avec un certificat stable : ses propres entrées du trousseau, relues sans rien demander après chaque mise à jour
    entrepot::secret::a_part("DomoTech");
    if system::autostart_enabled() && !cfg!(debug_assertions) { let _ = system::set_autostart(true); }
    let racine_defaut = entrepot::store::default_root();
    let fichier = directories::ProjectDirs::from("app", "entrepot", "Entrepot MacDroid").map(|d| d.config_dir().join("entrepot.json")).unwrap_or_else(|| racine_defaut.join(".entrepot.json"));
    let config = fichier.parent().unwrap_or(std::path::Path::new(".")).to_path_buf();
    // Même verrou que l'appli Rust : les deux utilisent le même dossier et le même port, une seule à la fois
    let Some(mut instance) = entrepot::instance::acquire(&config, Duration::from_secs(3)) else {
        entrepot::instance::show_other(&config);
        return Ok(json!({ "deja": true }));
    };
    std::thread::spawn(system::clean_update_leftovers);
    entrepot::calendar::init(&config);
    entrepot::calsettings::init(&config);
    let nom = services::friendly_name();
    let mut id = Identity::load_or_create(&fichier, &nom, &format!("{}.local", services::host_name()))?;
    if id.nom != nom { id.nom = nom.clone(); let _ = id.save(&fichier); }
    let racine = id.dossier.clone().unwrap_or(racine_defaut);
    let store = Store::new(&racine);
    store.ensure().context("dossier de DomoTech")?;
    let shared = Arc::new(Shared::new(Some(racine.join("journal.log"))));
    let evenement: Arc<dyn Fn(Value) + Send + Sync> = Arc::new(move |v| if let Ok(c) = CString::new(v.to_string()) { rappel(c.as_ptr()) });
    { let e = evenement.clone(); shared.on_change(move || e(json!({ "e": "change" }))); }
    { let e = evenement.clone(); instance.on_show(move || e(json!({ "e": "montre" }))); }
    std::mem::forget(instance);
    {
        let (s, j) = (store.clone(), shared.clone());
        std::thread::spawn(move || loop {
            let n = s.reorganize();
            if n > 0 { j.log(format!("{n} {} place (appli / année / mois / semaine)", if n > 1 { "sauvegardes remises à leur" } else { "sauvegarde remise à sa" })); }
            std::thread::sleep(Duration::from_secs(600));
        });
    }
    let rt = tokio::runtime::Builder::new_multi_thread().enable_all().worker_threads(2).build()?;
    let ctx = services::context(&id, store.clone(), shared.clone());
    let (jeton, reveil) = (ctx.token.clone(), ctx.wake.clone());
    let marche = services::start(&rt, &id, ctx, shared.clone());
    if marche.port != id.port {
        shared.log(format!("Port {} déjà pris : DomoTech écoute sur le port {}", id.port, marche.port));
        id.port = marche.port;
        let _ = id.save(&fichier);
    }
    let veille = services::watch_inbox(store.clone(), shared.clone());
    services::keep_awake_after_wake(reveil.clone(), shared.clone());

    // Santé reçue de l'iPhone
    let recoit_iphone = Arc::new(Mutex::new(false));
    let erreur_iphone = Arc::new(Mutex::new(None));
    let coffre = sante::Coffre::ouvre(&config).map_err(|e| format!("{e:#}"));
    if let Err(e) = &coffre { shared.log(format!("Santé fermée : {e}")); }
    let compteur = coffre.as_ref().ok().and_then(|c| c.donnees.lien.as_ref()).map(|l| l.compteur).unwrap_or(0);
    let iph = iphone::Ctx {
        coffre: Arc::new(RwLock::new(coffre)), jumelage: Default::default(), nom: Arc::new(RwLock::new(nom)), file: Default::default(), compteur: Arc::new(Mutex::new(compteur)), suivi: Default::default(),
        agenda: Arc::new(|| MOTEUR.get().and_then(|m| cal::pour_iphone(&m.agenda, &m.store).ok())),
        evenement: {
            let (e, s, r, x) = (evenement.clone(), shared.clone(), recoit_iphone.clone(), erreur_iphone.clone());
            Arc::new(move |t: &str| {
                if t == "agenda" { return e(json!({ "e": "change" })); }
                *r.lock().unwrap() = t == "debut";
                if let Some(m) = t.strip_prefix("recu:") { *x.lock().unwrap() = None; s.log(format!("iPhone : {m}")); }
                if let Some(m) = t.strip_prefix("erreur:") { *x.lock().unwrap() = Some(m.to_string()); s.log(format!("iPhone : envoi refusé ({m})")); }
                // Seule une réception finie change les mesures : relire toutes les pages au début, ou après un refus, ne servirait à rien
                e(json!({ "e": if t == "jumelage" { "jumelage" } else if t.starts_with("recu:") { "sante" } else { "change" } }));
            })
        },
    };
    // Essais : deux Mac sur un seul (port et nom à part), sans s'annoncer sur le Wi-Fi
    let essai = if cfg!(debug_assertions) { std::env::var("ENTREPOT_PORT_IPHONE").ok().and_then(|p| p.parse::<u16>().ok()) } else { None };
    if cfg!(debug_assertions) && essai.is_some() && let Ok(n) = std::env::var("ENTREPOT_NOM") { *iph.nom.write().unwrap() = n; }
    match std::net::TcpListener::bind(("0.0.0.0", essai.unwrap_or(iphone::PORT))).and_then(|l| { l.set_nonblocking(true)?; Ok(l) }) {
        Ok(l) => {
            let app = iphone::router(iph.clone());
            rt.spawn(async move { if let Ok(l) = tokio::net::TcpListener::from_std(l) { let _ = axum::serve(iphone::Porte::new(l), app).await; } });
            if let (Some(d), None) = (&marche.mdns, essai) { let _ = annonce(d, &id.nom); }
        }
        Err(e) => { *erreur_iphone.lock().unwrap() = Some(format!("port {} occupé ({e})", iphone::PORT)); }
    }
    entrepot::reminders::set_store(store.clone());
    {
        let e = evenement.clone();
        entrepot::reminders::watch(move |r| e(json!({ "e": "rappel", "carte": r.card, "jour": r.day, "fin": r.end, "de": r.trip.0, "mode": r.trip.1.id() })));
    }
    shared.log("DomoTech démarré, prêt à recevoir");
    let m = Moteur { store, shared, fichier, jeton, reveil, port: marche.port, config, iphone: iph, agenda: Default::default(), recoit_iphone, erreur_iphone, veille: Mutex::new(veille), maj: Mutex::new(None),
        identite: Mutex::new(id), _rt: rt, _mdns: marche.mdns, evenement };
    MOTEUR.set(m).map_err(|_| anyhow!("déjà démarré"))?;
    // Premier lancement : démarre avec la session (réglable) ; puis mises à jour, au lancement et une fois par jour
    std::thread::spawn(|| {
        let m = MOTEUR.get().unwrap();
        let premier = { let mut i = m.identite.lock().unwrap(); let p = !i.demarrage_regle; i.demarrage_regle = true; if p { let _ = i.save(&m.fichier); } p };
        if premier && !cfg!(debug_assertions) && system::set_autostart(true).is_ok() { m.shared.log("DomoTech se lancera à chaque ouverture de session (réglable dans Réglages)"); }
        reprend_historique(false);
        loop {
            if !m.identite.lock().unwrap().maj_manuelle && !cfg!(debug_assertions) { let _ = cherche_maj(m); }
            std::thread::sleep(Duration::from_secs(24 * 3600));
        }
    });
    Ok(json!({ "ok": true }))
}

fn annonce(d: &mdns_sd::ServiceDaemon, nom: &str) -> Result<()> {
    let h = format!("{}.local.", services::host_name());
    let i = mdns_sd::ServiceInfo::new(iphone::SERVICE, &format!("DomoTech {nom}"), &h, services::local_ip().unwrap_or_default().as_str(), iphone::PORT, None)?.enable_addr_auto();
    Ok(d.register(i)?)
}

fn cherche_maj(m: &Moteur) -> Result<Value> {
    let r = maj::cherche()?;
    *m.maj.lock().unwrap() = r.clone();
    (m.evenement)(json!({ "e": "change" }));
    Ok(json!(r))
}

/// Historique des sauvegardes Moni-vie et Moni-sport, quand leur mot de passe est retenu et qu'une nouvelle est arrivée.
fn reprend_historique(force: bool) -> Vec<String> {
    let m = MOTEUR.get().unwrap();
    let (mut dit, mut repris) = (vec![], false);
    for src in [Source::MoniVie, Source::MoniSport] {
        let Some(p) = m.store.latest(src) else { continue };
        let nom = p.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
        let deja = m.iphone.coffre.read().unwrap_or_else(|e| e.into_inner()).as_ref().map(|c| c.donnees.repris.get(src.id()) == Some(&nom)).unwrap_or(true);
        if deja && !force { continue; }
        let r = (|| -> Result<String> {
            let mdp = datasets::password(src).context("mot de passe non retenu")?;
            let zip = entrepot::stats::monivie::decrypt(&std::fs::read(&p)?, &mdp).map_err(|e| anyhow!("{e}"))?;
            let mut g = m.iphone.coffre.write().unwrap_or_else(|e| e.into_inner());
            let c = g.as_mut().map_err(|e| anyhow!(e.clone()))?;
            let (j, s) = c.reprend(&zip)?;
            c.donnees.repris.insert(src.id().into(), nom);
            c.garde()?;
            Ok(format!("{} : {j} jours de mesures et {s} séances repris", src.label()))
        })();
        match r {
            Ok(t) => { m.shared.log(t.clone()); dit.push(t); repris = true; }
            Err(e) => dit.push(format!("{} : {e}", src.label())),
        }
    }
    if repris { (m.evenement)(json!({ "e": "sante" })); }
    dit
}

static ANALYSE: Mutex<Option<(String, Value, Arc<sante::Vue>)>> = Mutex::new(None);

fn source(a: &Value) -> Result<Source> { a["source"].as_str().and_then(Source::from_id).context("appli inconnue") }

fn appel(texte: &str) -> Result<Value> {
    let a: Value = serde_json::from_str(texte)?;
    let m = MOTEUR.get().context("moteur non démarré")?;
    let methode = a["m"].as_str().unwrap_or("");
    let jour = |k: &str| a[k].as_str().and_then(|d| d.parse::<chrono::NaiveDate>().ok());
    let auj = tableau::aujourdhui();
    if let Some(c) = methode.strip_prefix("cal.") {
        if c == "prochains" { return Ok(cal::prochains(&m.agenda, &m.store, a["n"].as_u64().unwrap_or(4) as usize)); }
        return m.agenda.appel(c, &a, &m.store);
    }
    let vue = || m.iphone.coffre.read().unwrap_or_else(|e| e.into_inner()).as_ref().map(|c| c.vue()).map_err(|e| anyhow!(e.clone()));
    // Prises de sang : copie, et changement enregistré aussitôt
    let prises = || m.iphone.coffre.read().unwrap_or_else(|e| e.into_inner()).as_ref().map(|c| c.donnees.prises.clone()).map_err(|e| anyhow!(e.clone()));
    let change = |f: &dyn Fn(&mut sante::Donnees) -> Result<Value>| -> Result<Value> {
        let mut g = m.iphone.coffre.write().unwrap_or_else(|e| e.into_inner());
        let c = g.as_mut().map_err(|e| anyhow!(e.clone()))?;
        // Rien n'est changé en mémoire si l'enregistrement échoue
        let avant = c.donnees.clone();
        let r = f(&mut c.donnees).and_then(|r| { c.garde()?; Ok(r) });
        if r.is_err() { c.donnees = avant; }
        r
    };
    let periode = |d: Period| a["periode"].as_str().and_then(Period::from_id).unwrap_or(d);
    Ok(match methode {
        "etat" => etat(m),
        "rapport" => {
            let (src, p, d) = (source(&a)?, periode(Period::Week), jour("date").unwrap_or(auj).min(auj));
            match datasets::latest(&m.store, src) {
                Ok((data, f)) => {
                    let (du, au) = p.range(d);
                    json!({ "etat": "pret", "fichier": f, "titre": p.title(du, au), "precedent": p.previous_label(), "du": du, "au": au, "dernier": au >= auj, "rapport": datasets::report(&data, p, d, auj, a["incompletes"] == true) })
                }
                Err(datasets::Unavailable::NoBackup) => json!({ "etat": "vide" }),
                Err(e) => json!({ "etat": "erreur", "erreur": e.message(src) }),
            }
        }
        // ---------- Santé ----------
        "sante.mesures" => json!({ "mesures": tableau::mesures(&*vue()?, auj), "anneaux": tableau::anneaux(&*vue()?, jour("date").unwrap_or(auj)), "nuit": tableau::nuit_recente(&*vue()?, auj) }),
        "sante.courbe" => {
            let c: Vec<String> = a["cles"].as_array().map(|l| l.iter().filter_map(|x| x.as_str().map(str::to_string)).collect()).unwrap_or_default();
            tableau::courbe(&*vue()?, &c, a["periode"].as_str().unwrap_or("semaine"), jour("date").unwrap_or(auj).min(auj), auj)
        }
        "sante.nuit" => tableau::nuit(&*vue()?, jour("date")),
        "sante.tendances" => { let v = vue()?; json!({ "tendances": tableau::tendances(&v, auj), "signes": tableau::signes(&v, auj) }) }
        "sante.historique" => {
            let src = source(&a)?;
            if let Some(mdp) = a["mdp"].as_str() {
                let p = m.store.latest(src).context("aucune sauvegarde")?;
                entrepot::stats::monivie::decrypt(&std::fs::read(p)?, mdp).map_err(|e| anyhow!("{e}"))?;
                entrepot::secret::retient(src.id(), mdp).context("le trousseau refuse de garder ce mot de passe")?;
            }
            json!(reprend_historique(true))
        }
        "analyse" => {
            let v = vue()?;
            // Toutes les séries sont relues : gardé tant que rien n'a changé
            let nutri = match datasets::latest(&m.store, Source::NutriFood) { Ok((datasets::Loaded::NutriFood(d), f)) => Some((d, f)), _ => None };
            let cle = format!("{auj} {} {:p}", nutri.as_ref().map(|n| n.1.as_str()).unwrap_or(""), std::sync::Arc::as_ptr(&v));
            let mut g = ANALYSE.lock().unwrap_or_else(|e| e.into_inner());
            if g.as_ref().is_none_or(|x| x.0 != cle) { *g = Some((cle, analyse::bilan(&v, nutri.as_ref().map(|n| &*n.0), auj), v.clone())); }
            g.as_ref().unwrap().1.clone()
        }
        "repas.sante" => repas::bilan(&*vue()?, periode(Period::Week), jour("date").unwrap_or(auj).min(auj), auj),
        "sante.efface" => {
            // Efface tout ce que ce Mac garde de la santé (l'iPhone et les sauvegardes ne sont pas touchés)
            let mut g = m.iphone.coffre.write().unwrap_or_else(|e| e.into_inner());
            let c = g.as_mut().map_err(|e| anyhow!(e.clone()))?;
            let repris = std::mem::take(&mut c.donnees.repris);
            // Les documents restent dans leur dossier : sans cela ils seraient relus aussitôt
            let mut sang_ignores = std::mem::take(&mut c.donnees.sang_ignores);
            sang_ignores.extend(c.donnees.prises.drain(..).map(|p| p.id));
            c.donnees = sante::Donnees { lien: c.donnees.lien.take(), repris, sang_ignores, ..Default::default() };
            c.garde()?;
            c.nettoie_traces();
            // Jamais écrire au journal en tenant le coffre : l'état prend les deux verrous dans l'autre sens
            drop(g);
            m.shared.log("Santé effacée de ce Mac");
            Value::Null
        }
        // ---------- Bouger et bien-être ----------
        "bienetre" => { let b = appel(r#"{"m":"analyse"}"#)?; bienetre::page(&*vue()?, &b, auj, bienetre::minute()) }
        "muscu" => muscu::page(&*vue()?, auj),
        "ressenti.ajoute" | "ressenti.retire" | "muscu.garde" | "muscu.retire" | "ressenti.efface" | "objectif.choisit" => {
            let t = chrono::Local::now().timestamp_millis();
            let r = change(&|d| match methode {
                "ressenti.ajoute" => bienetre::ajoute(d, &a, t),
                "muscu.garde" => muscu::garde(d, &a),
                "muscu.retire" => muscu::retire(d, a["id"].as_str().context("id")?),
                "ressenti.retire" => bienetre::retire(d, a["id"].as_str().context("id")?),
                "ressenti.efface" => { d.ressentis.clear(); d.ressentis_iphone.clear(); Ok(Value::Null) }
                _ => bienetre::choisit(d, &a, auj, t),
            })?;
            (m.evenement)(json!({ "e": "sante" }));
            r
        }
        // ---------- Prises de sang ----------
        "sang" => sang::page(&prises()?, jour("date"), jour("avec")),
        "sang.dossier" => { let d = m.store.root().join("Prises de sang"); std::fs::create_dir_all(&d)?; json!(d) }
        "sang.connus" => m.iphone.coffre.read().unwrap_or_else(|e| e.into_inner()).as_ref().map(|c| json!(sang::connus(&c.donnees).collect::<Vec<_>>())).map_err(|e| anyhow!(e.clone()))?,
        "sang.lit" => {
            let (id, f) = (a["id"].as_str().context("id")?, a["fichier"].as_str().unwrap_or(""));
            let pages: Vec<Vec<sang::lecture::Morceau>> = serde_json::from_value(a["pages"].clone())?;
            let texte = pages.iter().map(|p| sang::lecture::en_lignes(p)).collect::<Vec<_>>().join("\n");
            let e = change(&|d| Ok(json!(sang::ajoute(d, id, f, &texte, a["image"] == true, auj))))?;
            // Jamais le nom du fichier ni un résultat dans le journal, qui n'est pas chiffré
            if e == "ajoutee" || e == "averifier" { m.shared.log(if e == "ajoutee" { "Prise de sang ajoutée" } else { "Prise de sang lue, à vérifier" }); (m.evenement)(json!({ "e": "sante" })); }
            e
        }
        "sang.corrige" => { change(&|d| { let p = d.prises.iter_mut().find(|p| Some(p.id.as_str()) == a["id"].as_str()).context("prise de sang introuvable")?; sang::corrige(p, &a, auj)?; Ok(Value::Null) })?; (m.evenement)(json!({ "e": "sante" })); Value::Null }
        "sang.retire" => { let id = a["id"].as_str().context("id")?; change(&|d| { d.prises.retain(|p| p.id != id); d.sang_ignores.insert(id.into()); Ok(Value::Null) })?; (m.evenement)(json!({ "e": "sante" })); Value::Null }
        // Relire aussi les documents retirés ou qui n'avaient rien donné
        "sang.relit" => change(&|d| { d.sang_ignores.clear(); d.sang_autres.clear(); Ok(Value::Null) })?,
        // ---------- IA du Mac : seulement des faits calculés ici ----------
        "ia.faits" => {
            if a["sujet"] == "sang" { json!(ia::faits_sang(&sang::page(&prises()?, jour("date"), jour("avec")), true)) }
            else { let b = appel(r#"{"m":"analyse"}"#)?; json!(ia::faits(&*vue()?, &b, &prises()?, auj, a["question"].as_str().unwrap_or(""), a["avant"].as_str().unwrap_or(""))) }
        }
        "ia.limite" => json!(ia::limite(a["question"].as_str().unwrap_or(""))),
        "ia.verifie" => json!(ia::inventes(a["texte"].as_str().unwrap_or(""), a["faits"].as_str().unwrap_or(""))),
        "sport.bilan" => sport::bilan(&*vue()?, periode(Period::Month), jour("date").unwrap_or(auj).min(auj), a["sport"].as_str()),
        "sport.records" => sport::records(&*vue()?),
        "sport.seance" => {
            let v = vue()?;
            let s = v.seances.iter().find(|s| Some(s.id.as_str()) == a["id"].as_str()).context("séance introuvable")?;
            let pts = match &s.trace { Some(t) => m.iphone.coffre.read().unwrap_or_else(|e| e.into_inner()).as_ref().map_err(|e| anyhow!(e.clone()))?.trace(t).unwrap_or_default(), None => vec![] };
            sport::detail(&v, s, &pts)
        }
        // ---------- Jumelages ----------
        "iphone.ouvre" => { m.iphone.jumelage.lock().unwrap().ouvre(); etat(m) }
        "iphone.ferme" => { m.iphone.jumelage.lock().unwrap().ferme(); etat(m) }
        "iphone.repond" => {
            let l = m.iphone.jumelage.lock().unwrap().repond(a["oui"] == true);
            if let Some(l) = l {
                let mut g = m.iphone.coffre.write().unwrap_or_else(|e| e.into_inner());
                let c = g.as_mut().map_err(|e| anyhow!(e.clone()))?;
                let nom = l.nom.clone();
                c.donnees.lien = Some(l);
                c.garde()?;
                drop(g);
                m.shared.log(format!("iPhone relié : {nom}"));
                *m.iphone.compteur.lock().unwrap() = 0;
            }
            etat(m)
        }
        // Identifiants Bluetooth pour réveiller l'iPhone relié (null : aucun iPhone)
        "iphone.reveil" => iphone::cle_reliee(&m.iphone).map(|k| json!({ "service": iphone::uuid(&k, "service"), "signal": iphone::uuid(&k, "signal") })).unwrap_or(Value::Null),
        "iphone.delie" => {
            let mut g = m.iphone.coffre.write().unwrap_or_else(|e| e.into_inner());
            let c = g.as_mut().map_err(|e| anyhow!(e.clone()))?;
            c.donnees.lien = None;
            c.garde()?;
            *m.iphone.suivi.lock().unwrap() = Default::default();
            drop(g);
            m.shared.log("iPhone délié");
            etat(m)
        }
        "android.qr" => {
            let mut i = m.identite.lock().unwrap().clone();
            i.port = m.port;
            json!(pairing_uri(&i, &format!("{}.local", services::host_name()), services::local_ip().as_deref(), services::mac_addr().as_deref()))
        }
        "android.nouveau" => {
            let mut i = m.identite.lock().unwrap();
            i.new_pairing();
            i.save(&m.fichier)?;
            *m.jeton.write().unwrap() = i.jeton.clone();
            m.shared.log("Nouveau QR code : le téléphone devra le scanner pour continuer à envoyer");
            Value::Null
        }
        // ---------- Fichiers et réglages ----------
        "importe" => {
            let mut n = 0;
            for f in a["fichiers"].as_array().context("fichiers")?.iter().filter_map(|x| x.as_str()) {
                let p = PathBuf::from(f);
                let nom = p.file_name().map(|x| x.to_string_lossy().into_owned()).unwrap_or_default();
                let b = std::fs::read(&p).with_context(|| nom.clone())?;
                let src = Source::detect(&nom, &b[..b.len().min(4096)]).with_context(|| format!("« {nom} » n'est pas une sauvegarde connue (NutriFood, MéloDyx, Moni-vie, Moni-sport, Calendrimoi)"))?;
                let sur = entrepot::store::safe_name(&nom).context("nom de fichier refusé")?;
                m.store.put_bytes(src, &sur, &b, None)?;
                m.shared.received(src, &nom);
                m.shared.log(format!("{} : {nom} ajouté à la main", src.label()));
                n += 1;
            }
            std::thread::spawn(|| reprend_historique(false));
            json!(n)
        }
        "dossier" => json!(m.store.root()),
        "dossier.deplace" => {
            let vers = entrepot::store::target_in(std::path::Path::new(a["chemin"].as_str().context("chemin")?));
            if vers != m.store.root() {
                m.store.move_to(&vers)?;
                m.shared.set_log_file(Some(vers.join("journal.log")));
                if let Some(w) = m.veille.lock().unwrap().as_mut() { use notify::Watcher; let _ = w.watch(&m.store.inbox(), notify::RecursiveMode::NonRecursive); }
                entrepot::reminders::set_store(m.store.clone());
                let mut i = m.identite.lock().unwrap();
                i.dossier = Some(vers.clone());
                i.save(&m.fichier)?;
                m.shared.log(format!("Le dossier de DomoTech est maintenant dans {}", vers.display()));
            }
            json!(vers)
        }
        "reglage.demarrage" => { system::set_autostart(a["oui"] == true)?; etat(m) }
        "reglage.reveil" => {
            let oui = a["oui"] == true;
            system::set_wake(oui)?;
            let mut i = m.identite.lock().unwrap();
            i.reveil = oui;
            i.save(&m.fichier)?;
            drop(i);
            *m.reveil.write().unwrap() = oui.then(|| system::WAKE_TIME.to_string());
            etat(m)
        }
        "reglage.maj" => { let mut i = m.identite.lock().unwrap(); i.maj_manuelle = a["oui"] != true; i.save(&m.fichier)?; drop(i); etat(m) }
        "maj.cherche" => cherche_maj(m)?,
        "maj.installe" => { maj::installe(|f, t| (m.evenement)(json!({ "e": "maj", "fait": f, "total": t })))?; Value::Null }
        "trajet.lien" => {
            let t = |k: &str| a[k].as_str().unwrap_or("").to_string();
            let mode = entrepot::travel::Mode::of(&t("mode"));
            let _ = entrepot::travel::estimate(&t("de"), &t("a"), mode);
            json!(entrepot::travel::map_url(&t("de"), &t("a"), mode))
        }
        _ => bail!("méthode inconnue : {methode}"),
    })
}

fn etat(m: &Moteur) -> Value {
    let i = m.identite.lock().unwrap().clone();
    // Recopié puis rendu : la suite lit le disque et attend le coffre, le journal ne doit pas attendre avec elle
    let (adresse, recoit, probleme, vu, journal) = {
        let s = m.shared.state.lock().unwrap();
        (s.address.clone(), s.receiving.clone(), s.problem.clone(), s.phone_seen, s.journal.iter().take(200).map(|(t, x)| json!({ "date": t.timestamp_millis(), "texte": x })).collect::<Vec<_>>())
    };
    let dernier = |src: Source| m.store.latest(src).map(|p| json!({ "nom": p.file_name().map(|n| n.to_string_lossy().into_owned()), "date": std::fs::metadata(&p).and_then(|x| x.modified()).ok().map(|t| chrono::DateTime::<chrono::Local>::from(t).timestamp_millis()) }));
    let g = m.iphone.coffre.read().unwrap_or_else(|e| e.into_inner());
    let j = m.iphone.jumelage.lock().unwrap();
    let suivi = *m.iphone.suivi.lock().unwrap();
    json!({
        "version": env!("CARGO_PKG_VERSION"), "nom": i.nom, "adresse": adresse, "ip": services::local_ip(), "recoit": recoit, "probleme": probleme,
        "iphone": { "agenda": suivi.agenda, "rendezVous": suivi.rendez_vous, "verrouille": suivi.verrouille },
        "telephoneVu": vu.map(|t| t.timestamp_millis()), "journal": journal,
        "sources": Source::ALL.iter().map(|x| (x.id().to_string(), dernier(*x).unwrap_or(Value::Null))).collect::<serde_json::Map<_, _>>(),
        "sante": match g.as_ref() {
            Ok(c) => json!({ "ouvert": true, "iphone": c.donnees.lien.as_ref().map(|l| &l.nom), "recu": c.donnees.recu, "resume": c.donnees.resume, "vide": c.donnees.sans_mesures(), "repas": repas::connus(&c.vue()),
                "repris": c.donnees.repris, "recoit": *m.recoit_iphone.lock().unwrap(), "erreur": *m.erreur_iphone.lock().unwrap() }),
            Err(e) => json!({ "ouvert": false, "vide": true, "repris": {}, "recoit": false, "resume": "", "erreur": e }),
        },
        "jumelage": { "ouvert": j.ouvert(), "code": j.demande.as_ref().filter(|d| d.etat == iphone::Etat::Attente).map(|d| &d.code), "nom": j.demande.as_ref().map(|d| &d.nom) },
        "dossier": m.store.root(), "config": m.config, "demarrage": system::autostart_enabled(), "reveil": i.reveil, "majAuto": !i.maj_manuelle, "maj": *m.maj.lock().unwrap(),
    })
}

fn reponse(f: impl FnOnce() -> Result<Value>) -> *mut c_char {
    // Une panique du moteur ne doit pas traverser vers Swift
    let r = std::panic::catch_unwind(std::panic::AssertUnwindSafe(f)).unwrap_or_else(|_| Err(anyhow!("erreur interne du moteur")));
    let t = match r { Ok(v) => json!({ "r": v }), Err(e) => json!({ "erreur": format!("{e:#}") }) };
    CString::new(t.to_string()).unwrap_or_default().into_raw()
}

/// Démarre le moteur. `rappel` reçoit les évènements (JSON), depuis n'importe quel fil ; le texte n'est valable que pendant l'appel.
#[unsafe(no_mangle)]
pub extern "C" fn dt_demarre(rappel: Rappel) -> *mut c_char { reponse(|| demarre(rappel)) }

/// Appelle le moteur : `{"m": "méthode", …}` → `{"r": …}` ou `{"erreur": …}`. À rendre avec `dt_libere`.
///
/// # Safety
/// `texte` : chaîne C valide, en UTF-8.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn dt_appel(texte: *const c_char) -> *mut c_char {
    if texte.is_null() { return reponse(|| bail!("appel vide")); }
    let t = unsafe { CStr::from_ptr(texte) }.to_string_lossy().into_owned();
    reponse(|| appel(&t))
}

/// # Safety
/// `p` : une réponse de `dt_demarre` ou `dt_appel`, rendue une seule fois.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn dt_libere(p: *mut c_char) {
    if !p.is_null() { drop(unsafe { CString::from_raw(p) }); }
}
