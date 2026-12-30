//! Ce que l'IA du Mac a le droit de dire : des faits déjà calculés ici, en phrases courtes, et rien d'autre.
//! Chaque nombre de sa réponse doit se trouver dans ces faits, sinon la réponse n'est pas montrée.

use crate::{sang, sante::Vue, sport, tableau};
use chrono::NaiveDate;
use entrepot::stats::Period;
use serde_json::Value;
use std::fmt::Write;

const MOIS: [&str; 12] = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"];

fn date(d: &Value) -> String {
    let Some(d) = d.as_str().and_then(|d| d.parse::<NaiveDate>().ok()) else { return String::new() };
    use chrono::Datelike;
    format!("{} {} {}", d.day(), MOIS[d.month0() as usize], d.year())
}

/// La prise de sang choisie : ce qui sort des valeurs de référence ou a changé, puis le reste en une ligne.
pub fn faits_sang(p: &Value, causes: bool) -> String {
    let mut t = String::new();
    let Some(l) = p["lignes"].as_array() else { return "Prises de sang : aucune.\n".into() };
    let _ = writeln!(t, "Prise de sang du {}.", date(&p["date"]));
    if p["compares"].as_u64().unwrap_or(0) > 0 { let _ = writeln!(t, "Conclusion déjà calculée : {}. {}", p["bilan"]["titre"].as_str().unwrap_or(""), p["bilan"]["texte"].as_str().unwrap_or("")); }
    let mut calmes = vec![];
    for x in l {
        let s = |k: &str| x[k].as_str().unwrap_or("");
        let (etat, sens) = (x["etat"].as_i64(), x["sens"].as_i64().unwrap_or(0));
        if matches!(etat, Some(0)) && sens == 0 { calmes.push(s("nom")); continue; }
        let _ = write!(t, "- {} : {}", s("nom"), s("texte"));
        match etat { Some(1) => { let _ = write!(t, ", TROP HAUT (référence : {})", s("bornes")); } Some(-1) => { let _ = write!(t, ", TROP BAS (référence : {})", s("bornes")); } Some(_) => { let _ = write!(t, ", normal (référence : {})", s("bornes")); } None => { let _ = write!(t, ", sans valeur de référence"); } }
        if !x["avant"].is_null() { let _ = write!(t, " ; avant, le {} : {}", date(&x["avant"]["date"]), x["avant"]["texte"].as_str().unwrap_or("")); 
            let _ = match s("verdict") {
                "revenu" => write!(t, " ; AMÉLIORATION : de retour à la normale"), "rapproche" => write!(t, " ; AMÉLIORATION, sans être encore normal"),
                "eloigne" => write!(t, " ; MOINS BIEN : s'éloigne de la normale"), "sorti" => write!(t, " ; MOINS BIEN : était normal, ne l'est plus"),
                "dehors" => write!(t, " ; pas de vrai changement (écart trop petit pour compter)"), _ => Ok(()),
            };
         }
        t.push('.');
        if causes { let _ = write!(t, " Rôle : {}", s("role")); if !s("causes").is_empty() { let _ = write!(t, " Causes fréquentes : {}", s("causes")); } }
        t.push('\n');
    }
    if !calmes.is_empty() { let _ = writeln!(t, "Résultats normaux et stables : {}.", calmes.join(", ")); }
    t
}

/// Sujets d'une question : (mots cherchés, mesures, partie du bilan). Un petit modèle répond mieux avec peu de faits, tous utiles.
const SUJETS: &[(&[&str], &[&str], &str)] = &[
    (&["sommeil", "dor", "nuit", "couch", "reveil", "fatigu"], &["sleep_total", "sleep_deep", "sleep_rem", "sleep_awake"], "sommeil"),
    (&["boug", "marche", "pas ", "activ", "sport", "seance", "entrain", "cour", "velo", "exercice", "bouge"], &["steps", "distance", "active_min", "active_kcal", "vo2max"], "charge"),
    (&["coeur", "cardia", "pouls", "tension", "vfc", "recup", "forme", "stress", "fatigu"], &["hr_resting", "hrv_sdnn", "hrv", "systolic", "diastolic", "spo2", "vo2max"], "recuperation"),
    (&["mang", "repas", "aliment", "calorie", "protein", "sucre", "nutri", "fibre", "glucide", "lipide", "maigr", "poids", "gross", "graisse"], &["energy_in", "protein", "carbs", "fat", "fiber", "sugar", "weight", "fat_ratio"], ""),
];
const MOTS_SANG: &[&str] = &["sang", "analyse", "labo", "cholesterol", "ferritine", "vitamine", "glycemie", "globule", "hemoglobine", "thyroide", "foie", "rein"];

/// Les faits utiles à cette question ; un résumé de tout si elle ne vise aucun sujet. Les jugements sont déjà faits : l'IA les répète.
pub fn faits(v: &Vue, bilan: &Value, prises: &[sang::Prise], auj: NaiveDate, question: &str) -> String {
    let q = format!("{} ", sang::lecture::plat(question).replace('œ', "oe"));
    let a = |l: &[&str]| l.iter().any(|m| q.contains(m));
    let sujets: Vec<_> = SUJETS.iter().filter(|s| a(s.0)).collect();
    let du_sang = a(MOTS_SANG);
    let general = sujets.is_empty() && !du_sang;
    let veut = |c: &str| if general { ["sleep_total", "hr_resting", "systolic", "diastolic", "weight", "steps", "active_min", "energy_in"].contains(&c) } else { sujets.iter().any(|s| s.1.contains(&c)) };
    let mut t = format!("Aujourd'hui : {}.\n", date(&serde_json::json!(auj)));
    let m = tableau::mesures(v, auj);
    let vieux = auj - chrono::Days::new(30);
    let sept = |c: &str| -> Vec<f64> { v.jours.get(c).map(|s| s.range(auj - chrono::Days::new(7)..auj).map(|x| *x.1).collect()).unwrap_or_default() };
    for x in m.as_array().into_iter().flatten() {
        let c = x["cle"].as_str().unwrap_or("");
        if !veut(c) || x["jour"].as_str().and_then(|d| d.parse::<NaiveDate>().ok()).is_none_or(|d| d < vieux) { continue; }
        let _ = write!(t, "- {} :", x["nom"].as_str().unwrap_or(""));
        // Un cumul du jour n'est pas fini : seule la moyenne a un sens
        match x["moyenne"].as_str() {
            Some(y) => { let _ = write!(t, " {y} {}", if x["cumul"] == true { "par jour, en moyenne sur les 7 derniers jours" } else { "en moyenne sur les 7 derniers jours" }); }
            None => { let _ = write!(t, " {} le {}", x["texte"].as_str().unwrap_or(""), date(&x["jour"])); }
        }
        if let Some(e) = x["evolution"].as_f64() {
            let p = (e * 100.0).round();
            if p.abs() < 5.0 { t.push_str(" ; stable par rapport à la semaine d'avant"); }
            else {
                let _ = write!(t, " ; en {} de {} % par rapport à la semaine d'avant", if p > 0.0 { "hausse" } else { "baisse" }, p.abs());
                match x["sens"].as_i64().unwrap_or(0) * p as i64 { 0 => {} n if n > 0 => t.push_str(", c'est plutôt bien"), _ => t.push_str(", c'est plutôt moins bien") }
            }
        }
        // Repères généraux pour un adulte (OMS, Haute Autorité de santé)
        let l = sept(c);
        if l.len() >= 5 {
            let (somme, moy) = (l.iter().sum::<f64>(), l.iter().sum::<f64>() / l.len() as f64);
            match c {
                "sleep_total" => t.push_str(if moy >= 420.0 { " ; c'est assez (7 h conseillées aux adultes)" } else { " ; c'est trop court (7 h conseillées aux adultes)" }),
                "active_min" => { let _ = write!(t, " ; {} minutes en 7 jours, {}", somme.round(), if somme >= 150.0 { "c'est assez (au moins 150 minutes par semaine conseillées)" } else { "ce n'est pas encore assez (au moins 150 minutes par semaine conseillées)" }); }
                _ => {}
            }
        }
        if c == "systolic" && let (Some(h), Some(b)) = (v.jours.get("systolic").and_then(|s| s.values().next_back()), v.jours.get("diastolic").and_then(|s| s.values().next_back())) {
            let _ = write!(t, " ; dernière tension {}/{}, {}", h.round(), b.round(), if *h < 135.0 && *b < 85.0 { "normale (sous 135/85 à la maison)" } else { "élevée (135/85 ou plus à la maison), à faire contrôler" });
        }
        t.push_str(".\n");
    }
    // Six derniers mois, pour les questions sur la durée
    if !general { for c in ["sleep_total", "steps", "active_min", "hr_resting", "hrv_sdnn", "weight", "energy_in"] {
        let (Some(x), Some(s)) = (crate::mesures::de(c).filter(|_| veut(c)), v.jours.get(c)) else { continue };
        let mut l = vec![];
        for i in (1..=6u32).rev() {
            use chrono::Datelike;
            let Some(d) = auj.with_day(1).and_then(|d| d.checked_sub_months(chrono::Months::new(i))) else { continue };
            let vals: Vec<f64> = s.range(d..d + chrono::Months::new(1)).map(|x| *x.1).collect();
            if vals.len() >= if c == "weight" { 2 } else { 10 } { l.push(format!("{} {}", MOIS[d.month0() as usize], tableau::texte(x, vals.iter().sum::<f64>() / vals.len() as f64))); }
        }
        if l.len() > 1 { let _ = writeln!(t, "- {}, moyenne de chaque mois : {}.", x.nom, l.join(", ")); }
    } }
    for (k, nom) in [("recuperation", "Récupération"), ("sommeil", "Bilan du sommeil"), ("charge", "Charge d'entraînement")] {
        let b = &bilan[k];
        if (general || sujets.iter().any(|s| s.2 == k)) && let Some(mot) = b["mot"].as_str() { let _ = writeln!(t, "- {nom} : {}. {}", mot.to_lowercase(), b["conseil"].as_str().unwrap_or("")); }
    }
    if general || sujets.iter().any(|s| s.2 == "charge") { for (p, nom) in [(Period::Week, "cette semaine"), (Period::Month, "ce mois-ci")] {
        let s = &sport::bilan(v, p, auj, None)["total"];
        let n = s["seances"].as_u64().unwrap_or(0);
        if n > 0 { let _ = writeln!(t, "- Sport {nom} : {n} séance{}, {} minutes, {} km.", if n > 1 { "s" } else { "" }, s["minutes"].as_f64().unwrap_or(0.0).round(), entrepot::stats::num(s["km"].as_f64().unwrap_or(0.0), 1)); }
    } }
    if general || du_sang { t.push_str(&faits_sang(&sang::page(prises, None, None), du_sang)); }
    t
}

/// Ce que ni l'appli ni l'IA ne peuvent dire. La réponse est écrite ici, sans passer par l'IA, qui pourrait rassurer ou inquiéter à tort.
pub fn limite(question: &str) -> Option<&'static str> {
    let q = format!(" {} ", sang::lecture::plat(question).split_whitespace().collect::<Vec<_>>().join(" "));
    let a = |l: &[&str]| l.iter().any(|m| q.contains(m));
    if a(&[" suicid", " me tuer", " mourir", " en finir"]) { return Some("Si vous pensez au suicide ou si vous vous sentez en danger, appelez le 3114, gratuit et ouvert jour et nuit, ou le 15. Vous pouvez aussi en parler tout de suite à un proche."); }
    if a(&[" infarctus", " avc ", " urgence", " mal a la poitrine", " douleur", " malaise", " essouffl", " evanoui"]) { return Some("DomoTech ne peut pas juger un symptôme. En cas de douleur dans la poitrine, de difficulté à respirer, de malaise ou de faiblesse soudaine, appelez le 15 ou le 112 sans attendre. Sinon, parlez-en à votre médecin."); }
    if a(&[" cancer", " tumeur", " leucemi", " maladie", " malade", " diagnosti", " diabet", " anemi", " cirrhose", " hepatite", " depressi", " enceinte", " carence", " grave", " infection", " insuffisance"]) { return Some("DomoTech ne peut pas dire si vous avez une maladie, ni l'écarter : il faut un examen et l'avis d'un médecin. Je peux en revanche vous aider à préparer ce rendez-vous : demandez-moi par exemple ce qui a changé dans votre dernière prise de sang."); }
    if a(&[" medicament", " traitement", " posologie", " dose", " doses", " comprime", " antibio", " complement", " ordonnance", " statine", " arreter de prendre"]) { return Some("DomoTech ne peut pas conseiller un médicament, un complément ou une dose. Demandez à votre médecin ou à votre pharmacien, qui connaissent votre situation. Je peux vous rappeler les résultats à leur montrer."); }
    None
}

/// Nombres du texte : valeur, décimales écrites, suivi d'une unité, jour d'une date.
fn nombres(t: &str) -> Vec<(f64, usize, bool, bool)> {
    let c: Vec<char> = t.chars().map(|c| if matches!(c, '\u{a0}' | '\u{202f}') { ' ' } else { c }).collect();
    let mut out = vec![];
    let mut i = 0;
    while i < c.len() {
        if !c[i].is_ascii_digit() { i += 1; continue; }
        // « HbA1c », « B12 », « T4 » : un nom, pas un nombre
        let nom = i > 0 && c[i - 1].is_alphabetic();
        let (mut n, mut d) = (String::new(), None::<usize>);
        while i < c.len() {
            if c[i].is_ascii_digit() { n.push(c[i]); if let Some(x) = &mut d { *x += 1; } i += 1; }
            else if d.is_none() && matches!(c[i], ',' | '.') && c.get(i + 1).is_some_and(|x| x.is_ascii_digit()) { n.push('.'); d = Some(0); i += 1; }
            // « 245 000 »
            else if d.is_none() && c[i] == ' ' && n.len() <= 3 && c[i + 1..].iter().take(3).filter(|x| x.is_ascii_digit()).count() == 3 && !c.get(i + 4).is_some_and(|x| x.is_ascii_digit()) { i += 1; }
            else { break; }
        }
        let suite: String = c[i..].iter().take(14).collect();
        let s = suite.trim_start();
        let mot: String = s.chars().take_while(|c| c.is_alphabetic()).collect();
        let mesure = s.starts_with(['%', '°', '/']) || sang::lecture::unite_au_debut(s).is_some() || ["h", "min", "minutes", "heures", "bpm", "kg", "km", "kcal", "g", "m", "ms", "ans"].contains(&mot.as_str());
        if !nom && let Ok(v) = n.parse() { out.push((v, d.unwrap_or(0), mesure, MOIS.contains(&mot.as_str()))); }
    }
    out
}

/// Nombres de la réponse absents des faits et de la question. Un arrondi est accepté, et un petit compte (« deux points », « 3 résultats »).
/// Un nombre écrit en lettres ne se vérifie pas : il est refusé aussi.
pub fn inventes(reponse: &str, faits: &str) -> Vec<String> {
    const LETTRES: [&str; 17] = ["onze", "douze", "treize", "quatorze", "quinze", "seize", "vingt", "vingts", "trente", "quarante", "cinquante", "soixante", "cent", "cents", "mille", "virgule", "dixieme"];
    let lettres = sang::lecture::plat(reponse).split_whitespace().find(|m| LETTRES.contains(m)).map(|m| format!("« {m} » en lettres"));
    let connus = nombres(faits);
    let mut l: Vec<String> = nombres(reponse).into_iter().filter(|(v, d, mesure, _)| {
        let k = 10f64.powi(*d as i32);
        // « 12 mars » n'autorise pas « 12 µg/L »
        !(connus.iter().filter(|x| !(*mesure && x.3)).any(|x| (x.0 - v).abs() < 1e-9 || x.1 > *d && ((x.0 * k).round() / k - v).abs() < 1e-9) || !mesure && *d == 0 && *v <= 10.0)
    }).map(|x| sang::num(x.0)).collect();
    l.dedup();
    l.extend(lettres);
    // Un jugement que le moteur n'a pas fait
    let r = format!(" {} ", sang::lecture::plat(reponse).split_whitespace().collect::<Vec<_>>().join(" "));
    for (mots, preuves) in [
        (&[" suffisant ", " suffisante ", " bougez assez ", " dormez assez ", " est assez "][..], &["c'est assez"][..]),
        (&[" trop haut", " trop eleve", " est eleve", " sont eleve", " peu eleve"], &["TROP HAUT", "élevée ("]),
        (&[" trop bas", " trop faible"], &["TROP BAS"]),
        (&[" valeur de reference", " valeurs de reference"], &["référence"]),
    ] { if let Some(m) = mots.iter().find(|m| r.contains(**m)) && !preuves.iter().any(|p| faits.contains(p)) { l.push(format!("le jugement « {} »", m.trim())); } }
    l
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn faits_du_sujet_et_jugements() {
        let auj = NaiveDate::from_ymd_opt(2026, 12, 30).unwrap();
        let mut d = crate::sante::Donnees::default();
        for (c, x) in [("sleep_total", 390.0), ("steps", 9000.0), ("active_min", 30.0), ("systolic", 142.0), ("diastolic", 80.0)] {
            d.iphone.jours.insert(c.into(), (0..20u64).map(|i| (auj - chrono::Days::new(i), x)).collect());
        }
        let f = |q: &str| faits(&d.vue(), &Value::Null, &[], auj, q);
        let s = f("Comment évolue mon sommeil ?");
        assert!(s.contains("6 h 30") && s.contains("trop court") && !s.contains("Pas :"), "{s}");
        let b = f("Est-ce que je bouge assez ?");
        assert!(b.contains("210 minutes en 7 jours, c'est assez") && !b.contains("sommeil"), "{b}");
        assert!(f("Ma tension ?").contains("142/80, élevée"));
        let g = f("Résume ma semaine");
        assert!(g.contains("sommeil") && g.contains("Pas :") && g.contains("Prises de sang : aucune"), "{g}");
    }

    #[test]
    fn nombre_invente_repere() {
        let f = "- Ferritine : 9 µg/L, TROP BAS (référence : 15 à 150) ; avant, le 12 mars 2025 : 32 µg/L.\n- Plaquettes : 254\u{202f}000 /mm³. - Sommeil : 7 h 24";
        assert!(inventes("Votre ferritine est à 9 µg/L, sous 15 (elle était à 32 en mars 2025). 2 points à voir. Plaquettes 254 000. Vitamine B12, HbA1c. Vous dormez 7 h 24.", f).is_empty());
        assert_eq!(inventes("La ferritine est passée de 32 à 12 µg/L.", f), ["12"]);
        assert_eq!(inventes("Baisse de 72 %, ou 5 g/L", f), ["72", "5"]);
        assert!(inventes("environ 2,1 g/L", "2,12 g/L").is_empty());
        assert!(!inventes("environ 2,2 g/L", "2,12 g/L").is_empty());
        assert!(!inventes("Vous mangez deux mille neuf cents kilocalories.", "2 096 kcal").is_empty());
        assert!(!inventes("6 h 36, ce qui est suffisant.", "6 h 36 ; c'est trop court").is_empty());
        assert!(inventes("231 minutes, c'est assez, et la vitamine D est trop basse.", "231 minutes, c'est assez ; TROP BAS").is_empty());
        assert!(!inventes("Votre tension est un peu élevée.", "tension : normale").is_empty());
        assert!(inventes("Deux résultats se sont améliorés, trois restent stables.", f).is_empty());
    }

    #[test]
    fn questions_pour_le_medecin() {
        for q in ["J'ai un cancer ?", "Suis-je diabétique ?", "Quel médicament prendre pour ma vitamine D ?", "J'ai mal à la poitrine", "Est-ce que c'est grave ?"] { assert!(limite(q).is_some(), "{q}"); }
        for q in ["Résume ma semaine", "Quels points noter pour mon prochain rendez-vous chez le médecin ?", "Qu'est-ce qui a changé dans ma dernière prise de sang ?", "Est-ce que je mange trop ?", "Ma récupération est-elle bonne ?"] { assert!(limite(q).is_none(), "{q}"); }
    }
}
