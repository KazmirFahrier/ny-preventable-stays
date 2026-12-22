"""Draws the brief's figures. Every number is read from exports/, written by SAS.

Usage: python build_figures.py <folder with the two Census 2020 cartographic boundary files>
  cb_2020_us_zcta520_500k and cb_2020_us_county_500k, from www2.census.gov/geo/tiger/GENZ2020/shp
"""
import sys, math, pathlib
import numpy as np, pandas as pd, shapefile
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.collections import PatchCollection
from matplotlib.path import Path
from matplotlib.patches import PathPatch, Patch
from matplotlib.lines import Line2D

HERE = pathlib.Path(__file__).parent; EXP = HERE.parent / "exports"; OUT = HERE / "figures"; GEO = pathlib.Path(sys.argv[1])
ORANGE, PURPLE, INK, MUTE, GRID, GREY = "#C8640A", "#6C4FB3", "#222222", "#666666", "#E4E4E4", "#B8B8B8"
plt.rcParams.update({"font.family": ["Arial", "Helvetica", "DejaVu Sans"], "font.size": 9, "axes.edgecolor": GRID, "axes.spines.top": False,
    "axes.spines.right": False, "axes.spines.left": False, "text.color": INK, "axes.labelcolor": MUTE, "xtick.color": MUTE, "ytick.color": MUTE,
    "xtick.major.size": 0, "ytick.major.size": 0, "svg.fonttype": "none", "pdf.fonttype": 42})
county = pd.read_csv(EXP / "fact_pqi_county.csv"); funnel = pd.read_csv(EXP / "zip_funnel_2023.csv", dtype={"zip": str})
year = pd.read_csv(EXP / "dim_year.csv"); area = pd.read_csv(EXP / "area_rates_2024.csv")
comp = funnel[funnel.pqi == "PQI_90"].copy()
def save(f, n):
    if n != "fig2_map": f.savefig(OUT / f"{n}.svg", bbox_inches="tight", pad_inches=.03)   # the map would be 12 MB as SVG
    f.savefig(OUT / f"{n}.png", dpi=300 if n == "fig2_map" else 200, bbox_inches="tight", pad_inches=.03); plt.close(f)

# 1. All 62 counties on one line, boroughs named
c = county[(county.pqi == "PQI_90") & (county.year == 2023) & (county.county != "Statewide")].sort_values("oe_ratio")
fig, ax = plt.subplots(figsize=(7.1, 2.75))
rest, boro = c[c.borough.isna()], c[c.borough.notna()]
h = np.zeros(len(rest)); xs = rest.oe_ratio.values; placed = []
for i, x in enumerate(xs):
    lv = 0
    while any(abs(x - px) < .017 and lv == pl for px, pl in placed): lv = -lv if lv < 0 else -(lv + 1)
    placed.append((x, lv)); h[i] = lv * .13
ax.scatter(xs, h, s=34, color=GREY, edgecolor="white", linewidth=.8, zorder=3)
up = {"Bronx": .55, "Staten Island": .95, "Manhattan": .55, "Queens": .95, "Brooklyn": .55}
for _, r in boro.iterrows():
    col = ORANGE if r.oe_ratio > 1.1 else PURPLE if r.oe_ratio < .9 else INK
    ax.plot([r.oe_ratio] * 2, [.07, up[r.borough] - .06], color=col, lw=.9, zorder=2)
    ax.scatter(r.oe_ratio, 0, s=95, color=col, edgecolor="white", linewidth=1.2, zorder=5)
    ax.text(r.oe_ratio + (.018 if r.borough == "Manhattan" else 0), up[r.borough], f"{r.borough}\n{r.oe_ratio:.2f}", ha={"Brooklyn": "right", "Manhattan": "left"}.get(r.borough, "center"), va="bottom", fontsize=9, weight="bold")
for n in (c.iloc[0], c.iloc[-1]):
    ax.text(n.oe_ratio, -.2, f"{n.county}\n{n.oe_ratio:.2f}", ha="center", va="top", fontsize=8, color=MUTE)
ax.axvline(1, color=INK, lw=1, zorder=1); ax.text(1.005, -.93, "as expected", fontsize=8, color=MUTE, va="bottom")
ax.set_ylim(-.95, 1.45); ax.set_yticks([]); ax.set_xticks([.5, .75, 1, 1.25, 1.5, 1.75]); ax.set_xlabel("Observed stays divided by expected stays, 2023")
save(fig, "fig1_counties")

# 2. Map
def patches(name, field, keep):
    r = shapefile.Reader(str(GEO / name / name)); k = [f[0] for f in r.fields[1:]].index(field)
    for rec in r.iterShapeRecords():
        if keep(rec.record):
            s = rec.shape; parts = list(s.parts) + [len(s.points)]; v, cd = [], []
            for a, b in zip(parts[:-1], parts[1:]):
                v += s.points[a:b]; cd += [Path.MOVETO] + [Path.LINETO] * (b - a - 2) + [Path.CLOSEPOLY]
            yield rec.record[k], Path(v, cd)
BINS = [(0, .5, "#4A3288"), (.5, .75, "#8E79C6"), (.75, .9, "#CFC6E6"), (.9, 1.1, "#F1F1F1"), (1.1, 1.25, "#F8CFA0"), (1.25, 1.5, "#E5903F"), (1.5, 99, "#A84C00")]
LAB = ["Under 0.5", "0.5 to 0.75", "0.75 to 0.9", "0.9 to 1.1", "1.1 to 1.25", "1.25 to 1.5", "1.5 or more"]; NODATA = "#D5D9DC"
shade = {}
for _, r in comp.iterrows():
    shade[r.zip] = NODATA if r.reliability in ("Suppressed", "Unreliable", "Not tested") else next(q for a, b, q in BINS if a <= r.oe_ratio < b)
Z = list(patches("cb_2020_us_zcta520_500k", "ZCTA5CE20", lambda r: r["ZCTA5CE20"] in shade))
C = list(patches("cb_2020_us_county_500k", "GEOID", lambda r: r["STATEFP"] == "36"))
fig, ax = plt.subplots(figsize=(7.1, 4.2))
ins = ax.inset_axes([.675, .40, .325, .55])
for A in (ax, ins):
    A.add_collection(PatchCollection([PathPatch(p) for _, p in C], facecolor=NODATA, edgecolor="none", zorder=1))
    A.add_collection(PatchCollection([PathPatch(p) for _, p in Z], facecolor=[shade[z] for z, _ in Z], edgecolor="white", linewidth=.12 if A is ax else .3, zorder=2))
    A.add_collection(PatchCollection([PathPatch(p) for _, p in C], facecolor="none", edgecolor="#8A8A8A", linewidth=.35 if A is ax else .8, zorder=3))
    A.set_xticks([]); A.set_yticks([]); [s.set_visible(False) for s in A.spines.values()]
ax.set_xlim(-80.0, -69.5); ax.set_ylim(40.45, 45.05); ax.set_aspect(1 / math.cos(math.radians(42.7)))
ins.set_xlim(-74.27, -73.69); ins.set_ylim(40.49, 40.92); ins.set_aspect(1 / math.cos(math.radians(40.7))); ins.set_facecolor("white")
[s.set_visible(True) or s.set_color("#8A8A8A") for s in ins.spines.values()]; ins.set_title("New York City", fontsize=8.5, loc="left", pad=3)
ax.legend(handles=[Patch(facecolor=q, edgecolor="#999", linewidth=.4, label=l) for (_, _, q), l in zip(BINS[::-1], LAB[::-1])] + [Patch(facecolor=NODATA, edgecolor="#999", linewidth=.4, label="Under 20 stays, no data")],
          title="Observed ÷ expected", loc="upper left", bbox_to_anchor=(0, 1.0), frameon=False, fontsize=7.5, title_fontsize=8, alignment="left", labelspacing=.2)
save(fig, "fig2_map")

# 3. Funnel, exact and widened limits
t = comp[comp.funnel_ratio.notna() & (comp.approx_exp >= 5)].copy(); phi = t.phi.iloc[0]
fig, ax = plt.subplots(figsize=(7.1, 2.95)); e = np.geomspace(5, 1500, 300)
from statistics import NormalDist
for z, ls in ((3.0902, "-"), (1.96, (0, (4, 3)))):
    hi = (1 + z * math.sqrt(phi) / (2 * np.sqrt(e))) ** 2; lo = np.clip(1 - z * math.sqrt(phi) / (2 * np.sqrt(e)), 0, None) ** 2
    ax.plot(e, hi, color=INK, lw=1, ls=ls); ax.plot(e, lo, color=INK, lw=1, ls=ls)
x = t.sort_values("approx_exp"); ax.fill_between(x.approx_exp, x.lo998, x.hi998, color="#EDEDED", lw=0, zorder=0)
hi, lo = t.funnel_result_adj == "Above the 99.8% limit", t.funnel_result_adj == "Below the 99.8% limit"
ax.scatter(t[~hi & ~lo].approx_exp, t[~hi & ~lo].funnel_ratio, s=9, color="#A9A9A9", alpha=.7, lw=0, zorder=2)
ax.scatter(t[hi].approx_exp, t[hi].funnel_ratio, s=26, color=ORANGE, edgecolor="white", lw=.6, zorder=4); ax.scatter(t[lo].approx_exp, t[lo].funnel_ratio, s=26, color=PURPLE, edgecolor="white", lw=.6, zorder=4)
for zc, dx, dy in (("14203", 6, 0), ("14621", 6, 4), ("10456", 6, 3), ("11691", 7, 0)):
    r = t[t.zip == zc].iloc[0]; ax.annotate(zc, (r.approx_exp, r.funnel_ratio), xytext=(dx, dy), textcoords="offset points", fontsize=8, va="center")
ax.axhline(1, color=GRID, lw=.8, zorder=1); ax.set_xscale("log"); ax.set_xlim(5, 1500); ax.set_ylim(0, 4.5); ax.set_xticks([5, 20, 100, 500, 1500]); ax.set_xticklabels(["5", "20", "100", "500", "1,500"]); ax.minorticks_off()
ax.set_xlabel("Expected stays in the ZIP, 2023 (approximate, log scale)"); ax.set_ylabel("Observed ÷ expected"); ax.grid(axis="y", color=GRID, lw=.6); ax.set_axisbelow(True)
ax.legend(handles=[Line2D([], [], marker="o", ls="", color=ORANGE, ms=5.5, label=f"Above the widened 99.8% limit ({(comp.funnel_result_adj=='Above the 99.8% limit').sum()})"), Line2D([], [], marker="o", ls="", color=PURPLE, ms=5.5, label=f"Below it ({(comp.funnel_result_adj=='Below the 99.8% limit').sum()})"),
    Line2D([], [], color=INK, lw=1, label="Widened 99.8% limit"), Line2D([], [], color=INK, lw=1, ls=(0, (4, 3)), label="Widened 95% limit"), Patch(color="#EDEDED", label="Chance alone, 99.8%")], frameon=False, fontsize=8, loc="upper right")
save(fig, "fig3_funnel")

# 4. Statewide series, broken at each software change
s = county[(county.county == "Statewide") & (county.pqi == "PQI_90")].merge(year, on="year").sort_values("year")
fig, ax = plt.subplots(figsize=(7.1, 2.35))
for _, g in s.groupby("version_segment"):
    ax.plot(g.year, g.observed, color=PURPLE, lw=2, marker="o", ms=5, mec="white", mew=.8)
    v = g.version.iloc[0].replace("v", ""); ax.text(g.year.mean(), 720, v, ha="center", fontsize=7.5, color=MUTE)
for y in s[s.new_version == 1].year: ax.axvline(y - .5, color=GREY, lw=.8, ls=(0, (2, 2)))
for y in (2009, 2023): r = s[s.year == y].iloc[0]; ax.text(y, r.observed + 55, f"{r.observed:,.0f}", ha="center", fontsize=8.5, weight="bold")
ax.text(2008.45, 640, "Software version", fontsize=7.5, color=MUTE, va="center"); ax.set_ylim(600, 1950); ax.set_xlim(2008.4, 2023.6); ax.set_xticks(range(2009, 2024, 2)); ax.set_yticks([800, 1200, 1600]); ax.set_yticklabels(["800", "1,200", "1,600"])
ax.grid(axis="y", color=GRID, lw=.6); ax.set_ylabel("Stays per 100,000 adults")
save(fig, "fig4_trend")

# 5. Age-adjusted rates by area
a = area.sort_values("adj_rate"); fig, ax = plt.subplots(figsize=(7.1, 2.3)); y = np.arange(len(a)); city = {"Bronx", "Brooklyn", "Manhattan", "Queens", "Staten Island"}
col = [PURPLE if n in city else "#8A8A8A" for n in a.area]
ax.hlines(y, a.adj_lo, a.adj_hi, color=col, lw=2); ax.scatter(a.adj_rate, y, color=col, s=34, edgecolor="white", lw=.8, zorder=3)
for i, r in enumerate(a.itertuples()): ax.text(r.adj_hi + 14, i, f"{r.adj_rate:,.0f}", va="center", fontsize=8)
ax.set_yticks(y); ax.set_yticklabels(a.area); [l.set_color(INK) for l in ax.get_yticklabels()]; ax.set_xlim(650, 1900); ax.grid(axis="x", color=GRID, lw=.6); ax.set_axisbelow(True)
ax.set_xticks([750, 1000, 1250, 1500, 1750]); ax.set_xticklabels(["750", "1,000", "1,250", "1,500", "1,750"]); ax.set_xlabel("Age-adjusted stays per 100,000 adults, 2024, with 95% confidence interval")
ax.legend(handles=[Line2D([], [], marker="o", color=PURPLE, label="New York City borough"), Line2D([], [], marker="o", color="#8A8A8A", label="Rest of the state")], frameon=False, fontsize=8, loc="lower right")
save(fig, "fig5_area_rates")
print("figures written")
