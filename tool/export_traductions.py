#!/usr/bin/env python3
"""Exporte les textes tamouls et cingalais à faire relire (docs/relecture/).

Une ligne par texte : clé, français, anglais, texte actuel, puis deux colonnes
vides « correction » et « commentaire » pour le relecteur. Sources : les
fichiers lib/l10n/app_*.arb et le tutoriel (lib/ui/tutorial_screen.dart).
Fichiers CSV en UTF-8 avec BOM (ouverts correctement par Excel et Google Sheets).
Relancer après chaque ajout de texte :  python3 tool/export_traductions.py
"""
import csv, json, os, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def arb(lang):
    with open(os.path.join(ROOT, 'lib/l10n', f'app_{lang}.arb'), encoding='utf-8') as f:
        d = json.load(f)
    return {k: v for k, v in d.items() if not k.startswith('@')}


def dart_strings(src):
    """Chaînes '...' d'un extrait Dart, avec les échappements \\' \\n \\\\."""
    out, i = [], 0
    while True:
        i = src.find("'", i)
        if i < 0:
            return out
        j, buf = i + 1, []
        while src[j] != "'":
            if src[j] == '\\':
                nxt = src[j + 1]
                buf.append({'n': '\n', "'": "'", '\\': '\\', '$': '$'}.get(nxt, nxt))
                j += 2
            else:
                buf.append(src[j])
                j += 1
        out.append(''.join(buf))
        i = j + 1


def tutorial():
    with open(os.path.join(ROOT, 'lib/ui/tutorial_screen.dart'), encoding='utf-8') as f:
        src = f.read()
    res = {}
    for lang in ['fr', 'en', 'ta', 'si']:
        start = src.index(f"  '{lang}': [")
        end = src.index('\n  ],', start)
        body = src[start + len(f"  '{lang}': ["):end]
        sections = []
        for tup in re.findall(r'\((.*?)\),\n', body + '\n', flags=re.S):
            strs = dart_strings(tup)
            # (titre, texte) : le titre est la 1re chaîne, le texte la suite concaténée
            sections.append((strs[0], ''.join(strs[1:])))
        res[lang] = sections
    return res


def main():
    fr, en = arb('fr'), arb('en')
    tuto = tutorial()
    os.makedirs(os.path.join(ROOT, 'docs/relecture'), exist_ok=True)
    for lang, name in [('ta', 'tamoul'), ('si', 'cingalais')]:
        cur = arb(lang)
        path = os.path.join(ROOT, 'docs/relecture', f'traductions_{lang}.csv')
        with open(path, 'w', encoding='utf-8-sig', newline='') as f:
            w = csv.writer(f)
            w.writerow(['clé', 'français', 'english', f'{name} (actuel)',
                        'correction proposée', 'commentaire'])
            for k in fr:
                w.writerow([k, fr[k], en.get(k, ''), cur.get(k, ''), '', ''])
            for i, ((tf, xf), (te, xe), (tl, xl)) in enumerate(
                    zip(tuto['fr'], tuto['en'], tuto[lang]), 1):
                w.writerow([f'tutoriel_{i}_titre', tf, te, tl, '', ''])
                w.writerow([f'tutoriel_{i}_texte', xf, xe, xl, '', ''])
        print(path, len(fr) + 2 * len(tuto[lang]), 'lignes')


if __name__ == '__main__':
    main()
