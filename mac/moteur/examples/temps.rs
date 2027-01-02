//! Temps de calcul avec six ans de mesures : `cargo run --release --example temps -- <dossier> <clé>` (données de `sante_demo`).
use base64::Engine;
use chrono::{Days, Local};
use std::time::Instant;

fn main() -> anyhow::Result<()> {
    let a: Vec<String> = std::env::args().collect();
    let cle: [u8; 32] = base64::engine::general_purpose::STANDARD.decode(&a[2])?.try_into().unwrap();
    let mut c = domotech_moteur::sante::Coffre::avec(std::path::Path::new(&a[1]).join("sante"), cle)?;
    let j = &mut c.donnees.iphone;
    for k in 1..6u64 {
        for s in j.jours.values_mut() { let l: Vec<_> = s.iter().take(400).map(|(d, v)| (*d - Days::new(400 * k), *v)).collect(); s.extend(l); }
        for s in j.heures.values_mut() { let l: Vec<_> = s.iter().take(29).map(|(d, v)| (*d - Days::new(29 * k), v.clone())).collect(); s.extend(l); }
        let l: Vec<_> = j.nuits.iter().take(400).map(|(d, v)| (*d - Days::new(400 * k), v.clone())).collect(); j.nuits.extend(l);
        let l: Vec<_> = j.seances.values().filter(|s| !s.id.contains('#')).cloned().map(|mut s| { let x = 400 * k as i64 * 86_400_000; s.debut -= x; s.fin -= x; s.id = format!("{}#{k}", s.id); (s.id.clone(), s) }).collect(); j.seances.extend(l);
    }
    let auj = Local::now().date_naive();
    let t = |n: &str, d: Instant| println!("{n:<22}{:>7.1} ms", d.elapsed().as_secs_f64() * 1000.0);
    let d = Instant::now(); let v = c.donnees.vue(); t("vue", d);
    let d = Instant::now(); let b = domotech_moteur::analyse::bilan(&v, None, auj); t("analyse", d);
    let d = Instant::now(); let _ = domotech_moteur::vie::page(&v, &b, auj, 900); t("vie", d);
    let d = Instant::now(); let _ = domotech_moteur::muscu::page(&v, auj); t("muscu", d);
    println!("{} jours, {} mesures, {} séances", v.jours["steps"].len(), v.jours.len(), v.seances.len());
    let d = Instant::now(); c.garde()?; t("garde", d);
    Ok(())
}
