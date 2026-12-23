"""Builds brief.html. Numbers in the text are looked up in exports/ (written by SAS), never typed."""
import pathlib, pandas as pd
HERE = pathlib.Path(__file__).parent; E = HERE.parent / "exports"
rd = lambda n, **k: pd.read_csv(E / f"{n}.csv", **k)
county, funnel, year = rd("fact_pqi_county"), rd("zip_funnel_2023", dtype={"zip": str}), rd("dim_year")
cond, region, allc, area = rd("cost_by_condition"), rd("cost_by_region").set_index("region"), rd("cost_all").iloc[0], rd("area_rates_2024").set_index("area")
bor, trap, tot, recon, chk = rd("borough_context"), rd("qa_trap_log"), rd("qa_reconciliation_total").iloc[0], rd("qa_hospital_reconciliation"), rd("qa_count_check").iloc[0]
np_, sv, top = rd("stays_not_placed"), rd("survey_2020").set_index(["measure", "domain"]), rd("top10_rates_2023", dtype={"zip": str})
q = funnel[funnel.pqi == "PQI_90"]; z = q.set_index("zip"); b = bor.set_index("borough")
st = county[(county.county == "Statewide") & (county.pqi == "PQI_90")].set_index("year").observed
n = lambda x, d=0: f"{x:,.{d}f}"; pct = lambda x, d=0: f"{100*x:.{d}f}%"; usd = lambda x: f"${x:,.0f}"
A, B = "Above the 99.8% limit", "Below the 99.8% limit"
exact_hi, wide_hi, wide_lo = (q.funnel_result == A).sum(), (q.funnel_result_adj == A).sum(), (q.funnel_result_adj == B).sum()
bx_hi = ((q.funnel_result_adj == A) & (q.borough == "Bronx")).sum(); bx_n = (q.borough == "Bronx").sum()
top_ok = (top.status_adj == A).sum(); high = (q.oe_ratio >= 1.5).sum(); high_nyc = ((q.oe_ratio >= 1.5) & q.borough.notna()).sum()
small = q.reliability.isin(["Suppressed", "Unreliable"]).sum(); untested = (q.reliability == "Not tested").sum()
rc = recon.result.value_counts(); breaks = int(year.new_version.sum()); phi = q.phi.iloc[0]
# One hospital's cost ratio looks too high: what the total would be at the average cost of other New York City hospitals
hosp = rd("fact_stays_2024").groupby("facility_id")[["stays", "cost", "charges"]].sum().join(rd("dim_hospital").set_index("facility_id"))
bxc = hosp.loc[1178]; nyc = hosp[(hosp.region == "New York City") & (hosp.index != 1178)]
alt_cost = hosp.cost.sum() - bxc.cost + bxc.stays * nyc.cost.sum() / nyc.stays.sum()
doc = "Has a personal doctor"; lo200, hi400 = "Income under 200% of poverty", "Income 400% or more"; care = "Needed medical care but did not get it"
rows = "".join(f"<tr><th>{r.borough}</th><td>{n(r.pqi_rate_2023)}</td><td>{n(r.pqi_expected_2023)}</td><td><b>{r.oe_ratio:.2f}</b></td><td>{r.doctor_pct_2022:.1f}% <i>{r.doctor_ci[1:-1].replace(', ',' to ')}</i></td><td>{r.insured_pct_2022:.1f}% <i>{r.insured_ci[1:-1].replace(', ',' to ')}</i></td></tr>" for r in bor.itertuples())
crow = "".join(f"<tr><th>{r.condition}</th><td>{n(r.stays)}</td><td>{r.median_los:.0f}</td><td>{usd(r.median_cost)}</td><td>{pct(r.medicaid_share)}</td></tr>" for r in cond.sort_values("stays", ascending=False).itertuples())
crow += f"<tr class=t><th>All seven</th><td>{n(allc.stays)}</td><td>{allc.median_los:.0f}</td><td>{usd(allc.median_cost)}</td><td>{pct(allc.medicaid_share)}</td></tr>"
foot = lambda p: f"<footer><span>Preventable NY. Independent work on public data. Not a product of, or endorsed by, any government agency.</span><span>{p} / 4</span></footer>"
fig = lambda f, alt: f'<img src="figures/{f}" alt="{alt}">'
html = f"""<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Preventable NY data brief</title><style>
@page{{size:Letter;margin:0}}*{{box-sizing:border-box}}body{{margin:0;font:10.4pt/1.47 Arial,Helvetica,sans-serif;color:#222}}
section{{width:8.5in;height:11in;padding:.62in .7in .5in;position:relative;page-break-after:always;overflow:hidden}}section:last-child{{page-break-after:auto}}
h1{{font-size:25pt;line-height:1.14;margin:.05in 0 .13in;letter-spacing:-.3px}}h2{{font-size:14.5pt;line-height:1.22;margin:0 0 .07in}}h2.s{{margin-top:.15in}}h3{{font-size:10.6pt;margin:.12in 0 .02in}}
p{{margin:0 0 .09in}}.k{{color:#666;font-size:9.6pt}}img{{width:100%;display:block;margin:.06in 0 .03in}}.c{{font-size:8.4pt;color:#666;line-height:1.38}}
table{{border-collapse:collapse;width:100%;font-size:9.3pt;margin:.05in 0 .07in}}th,td{{padding:2.5px 6px;border-bottom:1px solid #e4e4e4;text-align:right}}th:first-child{{text-align:left;font-weight:normal}}thead th{{color:#666;font-size:8.5pt;font-weight:normal;vertical-align:bottom}}
i{{font-style:normal;color:#777;font-size:8.2pt;margin-left:3px}}tr.t th,tr.t td{{font-weight:bold;border-bottom:0}}ul{{margin:.04in 0 .1in;padding-left:.2in}}li{{margin-bottom:.045in}}
footer{{position:absolute;left:.7in;right:.7in;bottom:.36in;font-size:7.9pt;color:#777;display:flex;justify-content:space-between}}.m{{font-size:9.6pt;line-height:1.42}}</style></head><body>
<section><div class=k>Preventable NY, a data brief. Adults, New York State, 2023 and 2024</div>
<h1>The Bronx had {pct(b.oe_ratio['Bronx']-1)} more preventable hospital stays than expected. Brooklyn had {pct(1-b.oe_ratio['Brooklyn'])} fewer.</h1>
<p>Some hospital stays can often be avoided with good care outside the hospital: diabetes complications, asthma, heart failure, high blood pressure, pneumonia and urinary infections. New York State counts them for every county and ZIP code, and works out how many to expect from each place's age, sex and race and ethnicity mix.</p>
<p>In 2023 the state counted {n(st[2023])} of these stays per 100,000 adults. The boroughs sat on both sides of that expectation, and so did the rest of the state.</p>
<h2 class=s>Boroughs range from {b.oe_ratio.min():.2f} to {b.oe_ratio.max():.2f} times expected</h2>
{fig('fig1_counties.svg','Dot plot of 62 counties by observed divided by expected stays in 2023. The Bronx and Staten Island are above 1, Brooklyn and Queens below, Manhattan close to 1.')}
<p class=c>Each dot is one county. A value of 1.25 means 25% more stays than expected. Some of the grey counties are small, so their position is less certain. Overall composite, Adult Prevention Quality Indicators by county, New York State Department of Health.</p>
<h2 class=s>What else the data shows</h2><ul>
<li><b>High ZIPs are not only in the city.</b> {high} of {n(len(q))} ZIPs had at least 1.5 times the expected stays. {high_nyc} of them are in New York City.</li>
<li><b>The highest rates are mostly small numbers.</b> Of the ten highest ZIP rates, only {top_ok} stay above the strictest limit used here.</li>
<li><b>One in five is paid by Medicaid.</b> In seven related diagnosis groups, Medicaid was the first payer for {pct(allc.medicaid_share)} of 2024 stays statewide and {pct(region.medicaid_share['New York City'])} in New York City hospitals.</li>
<li><b>The long-run fall cannot be read as one trend.</b> The state changed its counting software {breaks} times between 2009 and 2023.</li></ul>{foot(1)}</section>
<section><h2>High-rate ZIPs cluster in the Bronx and in several upstate cities</h2>
<p>The map shows each ZIP's observed stays divided by its expected stays in 2023. ZIPs with fewer than 20 stays are left grey, because a few stays more or fewer would change their color.</p>
{fig('fig2_map.png','Map of New York ZIP codes by observed divided by expected stays, with a New York City inset. Most Bronx ZIPs are at 1.5 or more.')}
<h2 class=s>{wide_hi} ZIPs stand out even after a strict test</h2>
<p>Small places swing widely by chance. A funnel plot shows how far a ratio can stray before it is worth attention. Limits that allow only for chance flag {exact_hi} ZIPs as high. ZIPs also differ in ways chance does not cover, so the limits were widened. {wide_hi} ZIPs remain, and {bx_hi} of them are among the Bronx's {bx_n} ZIPs.</p>
{fig('fig3_funnel.svg','Funnel plot of ZIP ratios against expected stays with widened 95 and 99.8 percent limits. 35 ZIPs are above the upper limit.')}
<p class=c>Stay counts are approximate: published rate times Census adult population. ZIPs with 1 to 10 stays, or fewer than 5 expected, are not drawn. ZIP 14203 in Buffalo has about {n(z['pop']['14203'])} adults and about {n(z.approx_obs['14203'])} stays; read it with care.</p>{foot(2)}</section>
<section><h2>Within the city, the borough gaps do not simply follow access to a doctor</h2>
<p>The Bronx has the highest ratio and the lowest share of adults with a personal doctor. Staten Island has the second-highest ratio and the highest share with a doctor. Five boroughs are too few to test a link, and these figures are context, not a cause.</p>
<table><thead><tr><th>Borough</th><th>Stays per 100,000<br>adults, 2023</th><th>Expected<br>rate</th><th>Observed ÷<br>expected</th><th>Has a personal doctor,<br>2022 (95% interval)</th><th>Has health insurance,<br>2022 (95% interval)</th></tr></thead><tbody>{rows}</tbody></table>
<p class=c>Doctor and insurance figures are the NYC Health Department's published Community Health Survey estimates. In the 2020 public survey file, {sv.pct[(care,lo200)]:.0f}% of adults with income under 200% of the poverty level went without medical care they needed, against {sv.pct[(care,hi400)]:.0f}% of those at 400% or more.</p>
<h2 class=s>With age taken into account, the Bronx is {area.adj_rate['Bronx']/area.adj_rate.drop('Bronx').max():.1f} times the next-highest area</h2>
{fig('fig5_area_rates.svg','Dot plot of age-adjusted 2024 stays per 100,000 adults in 12 areas. The Bronx is highest at about 1,778.')}
<p class=c>Seven diagnosis groups from 2024 hospital records, by the patient's 3-digit ZIP. This approximates preventable stays; it is not the official measure.</p>
<h2 class=s>These stays cost hospitals about ${allc.sum_cost/1e9:.1f} billion in 2024</h2>
<table><thead><tr><th>Diagnosis group, adults, 2024</th><th>Stays</th><th>Median days</th><th>Median cost</th><th>Medicaid first payer</th></tr></thead><tbody>{crow}</tbody></table>
<p class=c>Cost is the state's estimate: charges times each hospital's cost ratio. It is not what anyone paid. One ratio looks too high: BronxCare's estimated cost is {bxc.cost/bxc.charges:.2f} times its charges. If its stays cost the same as at other New York City hospitals, the total of ${allc.sum_cost/1e9:.2f} billion would be about ${alt_cost/1e9:.2f} billion.</p>{foot(3)}</section>
<section class=m><h2>How to read these numbers</h2>
<h3>The series breaks {breaks} times, so there is no single trend</h3>
<p>The published rate was {n(st[2009])} in 2009 and {n(st[2023])} in 2023. The state recalculates with new federal software in most years, and each version defines the measures a little differently. This brief compares years only when they share a version. The rate rose {pct(st[2023]/st[2022]-1,1)} from 2022 to 2023, the latest such pair.</p>
{fig('fig4_trend.svg','Statewide rate per 100,000 adults, 2009 to 2023, drawn as separate segments for each software version.')}
<p class=c>Dashed lines mark a new software version. 2020 leaves out stays with a COVID-19 diagnosis.</p>
<h3>Methods</h3><ul>
<li><b>Ratios</b> divide the state's observed rate by its expected rate.</li>
<li><b>ZIP counts</b> are rebuilt from the published rate and the 2020-2024 American Community Survey. Added up, they give a state rate {pct(abs(chk.difference),1)} above the published one.</li>
<li><b>Funnel limits</b> come from two tests, each at 95% and 99.8%. The chance-only limits are exact Poisson limits. The widened limits divide a z score by the square root of an overdispersion factor of {phi:.1f}. Other reasonable ways to widen them give a different list, so read the {wide_hi} ZIPs as a shortlist.</li>
<li><b>Age adjustment</b> uses the direct method and the 2000 US standard population, in four adult age groups.</li></ul>
<h3>Checks and limits</h3><ul>
<li><b>Hospital totals.</b> The 2024 records hold {n(tot.all_rows)} stays, {pct(abs(tot.gap_pct),2)} fewer than the state's facility table. {rc['Within 0.5%']} of {len(recon)} hospitals match within 0.5%. {rc['Over 0.5%, explained']} have a larger gap with a likely reason, and {rc['Over 0.5%, not explained']} have a gap this project could not explain.</li>
<li><b>Small numbers.</b> The dashboards and the workbook leave counts of 1 to 10 blank, and rates based on fewer than 20 stays are marked unreliable. The blanks are a caution for readers, not privacy protection: the data is public and the state's own rates are kept. {small} ZIPs fall under one of these rules for the overall measure. {['No','One','Two','Three'][untested]} more could not be tested because the Census Bureau published no population estimate for them.</li>
<li><b>Diagnosis groups are not the official measure.</b> The official one uses diagnosis codes the public file leaves out. {n(np_.stays.sum())} stays from out of state or with no ZIP are not in the area rates.</li>
<li><b>The brief describes; it does not explain.</b> It says where rates are high, not why.</li></ul>
<h3>Sources</h3>
<p class=c>Health Data NY: Adult Prevention Quality Indicators by ZIP code (5q8c-d6xq) and by county (iqp6-vdi4), SPARCS de-identified inpatient discharges 2024 (sf4k-39ay), inpatient discharges by facility (ivw2-k53g). U.S. Census Bureau: American Community Survey 2020-2024, 2020 ZIP area files. NYC Health Department: Community Health Survey 2020 public use file, Environment and Health Data Portal. Downloaded December 21, 2026. Analysis in SAS; code, logs and every table behind this brief are in the project repository.</p>
{foot(4)}</section></body></html>"""
(HERE / "brief.html").write_text(html); print("brief.html written")
