//! Imprime les faits donnés à l'IA à partir d'une santé inventée : `cargo run --example sang_demo -- <dossier de config> <clé base64>`.
use base64::Engine;
fn main() -> anyhow::Result<()> {
    let a: Vec<String> = std::env::args().collect();
    let cle: [u8; 32] = base64::engine::general_purpose::STANDARD.decode(&a[2])?.try_into().unwrap();
    let c = domotech_moteur::sante::Coffre::avec(std::path::Path::new(&a[1]).join("sante"), cle)?;
    let (v, auj) = (c.vue(), chrono::Local::now().date_naive());
    for q in &a[3..] { println!("{}\n@@{q}", domotech_moteur::ia::faits(&v, &domotech_moteur::analyse::bilan(&v, None, auj), &c.donnees.prises, auj, q, "").unwrap_or_default()); println!("====="); }
    println!("{}", domotech_moteur::ia::faits_sang(&domotech_moteur::sang::page(&c.donnees.prises, None, None), true));
    Ok(())
}
