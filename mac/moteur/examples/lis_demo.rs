use domotech_moteur::sang::lecture::*;
fn main() { for f in std::env::args().skip(1) {
    let v: serde_json::Value = serde_json::from_slice(&std::fs::read(&f).unwrap()).unwrap();
    let p: Vec<Vec<Morceau>> = serde_json::from_value(v["pages"].clone()).unwrap();
    let t = p.iter().map(|p| en_lignes(p)).collect::<String>();
    println!("===== {f}\n{t}-----");
    let l = lit(&t, chrono::Local::now().date_naive(), v["image"] == true);
    println!("date {:?} né {:?} labo {}", l.date, l.naissance, l.labo);
    for v in l.valeurs { println!("{} {} [{}]{}", v.code, v.texte(), v.bornes(), if v.douteuse() { " ?" } else { "" }); }
} }
