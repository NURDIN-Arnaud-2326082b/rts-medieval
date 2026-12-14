"""Vérifie les traductions : chaque phrase française du jeu doit exister dans
chaque fichier scripts/lang/<code>.gd, avec les mêmes marqueurs %d / %s.

Usage : python tools/check_i18n.py          (rapport)
        python tools/check_i18n.py --keys   (liste des clés)
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "scripts"
LANGS = ["en", "de", "es", "it", "pt", "pl", "ru", "zh", "ja", "ko"]
STR = r'"((?:[^"\\]|\\.)*)"'

# Phrases passées à L.t() de façon indirecte (listes, dictionnaires, menus).
EXTRA = [
    "Nécessite l'Âge sombre", "Nécessite l'Âge féodal", "Nécessite l'Âge des châteaux",
    "%s entre dans l'Âge féodal !", "%s entre dans l'Âge des châteaux !",
    "Sire Aldric", "Dame Isaure", "Baron Gautier", "Comtesse Mahaut",
    "cavalerie", "piquiers", "infanterie", "archers", "bâtiments",
    "Inactif", "Se déplace", "Récolte", "Rapporte des ressources", "Construit", "Combat",
    "Durée d'un tour (joueurs humains)", "Illimitée", "Facile", "Normale",
    "Difficile", "Ressources de départ", "Standard", "Abondantes", "Exploration",
    "Débutant", "Expert", "Apprend les bases : économie lente, petites attaques très tardives.", "Joue tranquillement, attaque vers 13 minutes avec de petites armées.", "Adversaire équilibré : économie correcte, attaques régulières.", "Bonne économie, deuxième hôtel de ville, adapte son armée à la vôtre.", "Économie optimisée et légère prime de récolte, harcèle vos villageois, attaque tôt.",
    "Brouillard de guerre", "Carte révélée", "Vitesse du jeu", "Rapide (x1,5)", "Très rapide (x2)",
    "Carte", "Carte aléatoire",
    "Vallée des Quatre Couronnes", "Plaines Dorées", "Bois Profonds", "Les Deux Rives",
    "Un lac central, des forêts éparses et de l'or autour du lac.",
    "Terrain ouvert, peu de bois, beaucoup d'or au centre : parties rapides et agressives.",
    "Forêt dense percée de chemins : bases faciles à défendre, parties longues.",
    "Une rivière coupe la carte en deux ; trois gués permettent de la traverser.",
]


def unescape(s):
    return s.encode("utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8")


def game_keys():
    keys = []
    for f in sorted(SCRIPTS.rglob("*.gd")):
        if "lang" in f.parts:
            continue
        src = f.read_text(encoding="utf-8")
        keys += re.findall(r"L\.t\(" + STR + r"\)", src)
        if f.name == "data.gd":
            keys += re.findall(r'"(?:name|desc)": ' + STR, src)
            for const in ("RES_NAME", "AGE_NAMES", "PCOLOR_NAMES", "RES_LABEL"):
                body = re.search(r"const " + const + r" := [\[{](.*?)[\]}]\n", src).group(1)
                vals = re.findall(STR, body)
                keys += vals[1::2] if body.lstrip().startswith('"') and ":" in body else vals
    keys += EXTRA
    out = []
    for k in keys:
        k = unescape(k)
        if k not in out and not k.startswith("@"):
            out.append(k)
    return out


def load_table(code):
    path = SCRIPTS / "lang" / (code + ".gd")
    if not path.exists():
        return None
    src = path.read_text(encoding="utf-8")
    pairs = re.findall(r"^\s*" + STR + r"\s*:\s*" + STR + r",?\s*$", src, re.M)
    table = {unescape(a): unescape(b) for a, b in pairs}
    for m in re.finditer(r'^\s*"(@\w+)"\s*:\s*"""(.*?)""",?\s*$', src, re.M | re.S):
        table[m.group(1)] = m.group(2)
    return table


def marks(s):
    return sorted(re.findall(r"%[-0-9]*[ds%]", s))


def main():
    keys = game_keys()
    if "--keys" in sys.argv:
        print("\n".join(keys))
        return 0
    long_keys = sorted((load_table("fr") or {}).keys())
    bad = 0
    for code in LANGS:
        t = load_table(code)
        if t is None:
            print(f"{code}: fichier absent")
            bad += 1
            continue
        missing = [k for k in keys + long_keys if k not in t]
        wrong = [k for k in keys if k in t and marks(k) != marks(t[k])]
        unused = [k for k in t if k not in keys and k not in long_keys]
        print(f"{code}: {len(t)} entrées, {len(missing)} manquantes, {len(wrong)} marqueurs incorrects, {len(unused)} inutilisées")
        for k in missing:
            print("   manque :", k)
        for k in wrong:
            print("   marqueurs :", k, "->", t[k])
        for k in unused:
            print("   inutilisée :", k)
        bad += len(missing) + len(wrong)
    print(f"{len(keys)} phrases + {len(long_keys)} textes longs")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
