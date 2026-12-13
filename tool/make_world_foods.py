# Regenerates assets/food/world_foods.tsv (per 100 g).
# Input: data/tempolife-foods.csv from the npm package tempo-food-db (CC BY 4.0, "Food nutrition data from
# TempoLife (tempolife.app), CC-BY-4.0"). Only rows whose source is usda_sr_legacy are kept: those are
# USDA FoodData Central SR Legacy values (public domain). First row wins when a name repeats.
# Then run tool/add_micros.py to add salt, vitamins and minerals.
# Usage: python3 tool/make_world_foods.py tempolife-foods.csv assets/food/world_foods.tsv
import csv, sys
src, out = sys.argv[1], sys.argv[2]
seen = set()
rows = []
def n(v):
    try:
        x = round(float(v), 1)
        return ('%g' % x)
    except Exception:
        return ''
for x in csv.DictReader(open(src, encoding='utf-8')):
    if x['source'] != 'usda_sr_legacy':
        continue
    name = ' '.join(x['name'].replace('\t', ' ').split())
    if not name or name.lower() in seen or n(x['calories']) == '':
        continue
    seen.add(name.lower())
    rows.append([name, n(x['calories']), n(x['protein']) or '0', n(x['carbs']) or '0', n(x['fat']) or '0', n(x['fiber']), n(x['sugar'])])
with open(out, 'w', encoding='utf-8') as o:
    for r in rows:
        o.write('\t'.join(r) + '\n')
print(len(rows))
