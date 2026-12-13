# Adds salt, saturated fat, vitamins and minerals to assets/food/world_foods.tsv (per 100 g).
# Inputs:
#   the current world_foods.tsv (name, kcal, protein, carbs, fat, fibre, sugar; from tool/make_world_foods.py),
#   FOOD_DES.txt and ABBREV.txt from USDA National Nutrient Database for Standard Reference, Release 28 (public
#   domain; bundled in the npm package fda-nutrient-database, MIT), and tempolife-foods.csv (salt column).
# Matching: exact food name first. Otherwise one SR28 food with the same first word, the same calories (within 1),
# protein and fat (within 0.15 g) and mostly the same words. Foods with no match keep only their salt from TempoLife.
# Extra columns, in order: sat fat g, sodium mg, potassium mg, calcium mg, iron mg, magnesium mg, zinc mg,
# vitamin C mg, vitamin D mcg, vitamin B12 mcg, folate mcg DFE, vitamin A mcg RAE.
# Usage: python3 tool/add_micros.py world_foods.tsv FOOD_DES.txt ABBREV.txt tempolife-foods.csv out.tsv
import csv, re, sys
world, des_p, abb_p, tempo_p, out = sys.argv[1:6]
def norm(s): return re.sub(r'[^a-z0-9]+', ' ', s.lower()).strip()
def num(x):
    try: return float(x)
    except: return None
ab = {}
for line in open(abb_p, encoding='latin-1'):
    f = [x.strip('~') for x in line.rstrip('\r\n').split('^')]
    ab[f[0]] = f
des, byfirst = {}, {}
for line in open(des_p, encoding='latin-1'):
    f = [x.strip('~') for x in line.rstrip('\r\n').split('^')]
    if f[0] not in ab: continue
    n = norm(f[2]); des[n] = f[0]
    byfirst.setdefault(n.split(' ')[0], []).append((n, f[0]))
salt = {}
for x in csv.DictReader(open(tempo_p, encoding='utf-8')):
    if x['source'] != 'usda_sr_legacy': continue
    name = ' '.join(x['name'].replace('\t', ' ').split()).lower()
    if name not in salt and num(x['salt']) is not None: salt[name] = num(x['salt'])
# ABBREV columns (0-based): 44 sat fat, 15 sodium, 14 potassium, 10 calcium, 11 iron, 12 magnesium, 16 zinc,
# 20 vit C, 41 vit D mcg, 31 vit B12, 29 folate DFE, 33 vit A RAE
cols = [44, 15, 14, 10, 11, 12, 16, 20, 41, 31, 29, 33]
def fmt(v):
    if v is None: return ''
    return '%g' % round(v, 2)
exact = fuzzy = none = 0
lines = []
for line in open(world, encoding='utf-8'):
    c = line.rstrip('\n').split('\t')[:7]
    if len(c) < 7: continue
    n = norm(c[0]); nd = des.get(n)
    if nd is None:
        kcal, p, fat = float(c[1]), float(c[2]), float(c[4])
        words = set(n.split())
        cands = []
        for dn, d in byfirst.get(n.split(' ')[0], []):
            r = ab[d]
            if num(r[3]) is None or num(r[4]) is None or num(r[5]) is None: continue
            if abs(num(r[3]) - kcal) > 1 or abs(num(r[4]) - p) > 0.15 or abs(num(r[5]) - fat) > 0.15: continue
            dw = set(dn.split())
            if len(words & dw) / len(words | dw) < 0.6: continue
            cands.append(d)
        if len(cands) == 1: nd = cands[0]; fuzzy += 1
    else:
        exact += 1
    if nd is not None:
        r = ab[nd]
        extra = [fmt(num(r[i])) for i in cols]
    else:
        none += 1
        s = salt.get(c[0].lower())
        extra = [''] + [fmt(s * 400) if s is not None else ''] + [''] * 10
    lines.append('\t'.join(c + extra))
open(out, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
print('exact', exact, 'fuzzy', fuzzy, 'none', none)
