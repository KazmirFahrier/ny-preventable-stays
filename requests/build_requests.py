"""Builds the three one-page answers. Figures come from exports/request_*.csv and code excerpts from the .sas files."""
import pathlib, html, pandas as pd
H = pathlib.Path(__file__).parent; E = H.parent / "exports"
r1, r2, r3 = (pd.read_csv(E / f"request_{n}.csv", dtype={"zip": str}) for n in ("1_district_17", "2_medicaid_hospitals", "3_bronx_trend"))
n = lambda x: "" if pd.isna(x) else f"{x:,.0f}"; sg = lambda x: "" if pd.isna(x) else f"{x:+.1f}%"
CSS = """@page{size:Letter;margin:0}*{box-sizing:border-box}body{margin:0;font:10pt/1.45 Arial,Helvetica,sans-serif;color:#222}
section{width:8.5in;height:11in;padding:.55in .7in;position:relative;overflow:hidden}.k{color:#666;font-size:9.2pt}h1{font-size:17pt;line-height:1.2;margin:.03in 0 .1in}h2{font-size:11pt;margin:.13in 0 .03in}
p{margin:0 0 .07in}blockquote{margin:0 0 .09in;padding:.07in .12in;background:#f4f2f8;border-left:3px solid #6C4FB3}table{border-collapse:collapse;width:100%;font-size:8.9pt;margin:.04in 0}
th,td{padding:2.6px 5px;border-bottom:1px solid #e4e4e4;text-align:right}th:first-child,td.l,th.l{text-align:left}thead th{color:#666;font-weight:normal;font-size:8.3pt;vertical-align:bottom}tbody th{font-weight:normal}td.b{border-left:2px solid #999}th.b{border-left:2px solid #999}
pre{font:7.7pt/1.36 Menlo,Consolas,monospace;background:#f7f7f7;padding:.07in .1in;margin:.04in 0;white-space:pre-wrap}ul{margin:.02in 0;padding-left:.18in}li{margin-bottom:.03in}.c{color:#666;font-size:8.4pt}
footer{position:absolute;left:.7in;right:.7in;bottom:.35in;font-size:7.8pt;color:#777}"""
def code(f, a, b):
    s = (H / f).read_text(); i = s.index(a); return f"<pre>{html.escape(s[i:s.index(b, i) + len(b)].rstrip())}</pre>"
def page(name, no, title, ask, body, extra=""):
    (H / f"{name}.html").write_text(f"""<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>{title}</title><style>{CSS}{extra}</style></head><body><section>
<div class=k>Mock data request {no} of 3. The requester is invented; the data and the answer are real.</div><h1>{title}</h1><blockquote>{ask}</blockquote>{body}
<footer>Preventable NY. Independent work on public data. Not a product of, or endorsed by, any government agency.</footer></section></body></html>""")

# 1 ---------------------------------------------------------------
yrs = sorted(r1.year.unique()); ver = r1.drop_duplicates("year").set_index("year").version; brk = [y for a, y in zip(yrs, yrs[1:]) if ver[a] != ver[y]]
W, X = r1.pivot(index="zip", columns="year", values="observed"), r1.pivot(index="zip", columns="year", values="oe_ratio")
last = r1[r1.year == yrs[-1]].set_index("zip").sort_values("share_in_district", ascending=False)
cl = lambda y: " class=b" if y in brk else ""
rows = "".join(f"<tr><th>{z}</th><td>{100*r.share_in_district:.0f}%</td>" + "".join(f"<td{cl(y)}>{n(W.loc[z, y])}</td>" for y in yrs) + f"<td class=b><b>{r.oe_ratio:.1f}</b></td><td>{n(r.approx_stays_2023)}</td></tr>" for z, r in last.iterrows())
up = (W[yrs[-1]] > W[yrs[-2]]).sum(); hi = last.oe_ratio.idxmax(); j = W.loc["10474"]
page("request_1_council_district", 1, f"All {len(last)} ZIPs in Council District 17 had more preventable stays than expected in {yrs[-1]}",
 "<b>Council office:</b> What is the preventable hospital stay rate in our district's ZIP codes over the last five years?",
 f"""<p>In {yrs[-1]}, the ZIPs ran from {last.oe_ratio.min():.1f} to {last.oe_ratio.max():.1f} times their expected rate. {hi} was highest, at {n(W.loc[hi, yrs[-1]])} stays per 100,000 adults. All {len(last)} are above what chance alone would explain.</p>
<p>From {yrs[-2]} to {yrs[-1]}, the rate rose in {up} of the {len(last)} ZIPs. Those are the only two neighboring years here that can be compared.</p>
<table><thead><tr><th>ZIP</th><th>Homes in<br>district</th>{''.join(f'<th{cl(y)}>{y}</th>' for y in yrs)}<th class=b>Observed ÷<br>expected, {yrs[-1]}</th><th>Approx. stays,<br>{yrs[-1]}</th></tr></thead><tbody>{rows}</tbody></table>
<p class=c>Stays per 100,000 adults, overall composite. A heavy line marks a new version of the state's counting software. Do not compare numbers across it.</p>
<h2>How to use this</h2><ul><li><b>A ZIP rate covers the whole ZIP.</b> Only 10459 and 10474 lie fully inside the district. A ZIP is listed when at least 10% of its homes are in the district.</li>
<li><b>10474 is small.</b> It had about {n(last.approx_stays_2023['10474'])} stays in {yrs[-1]}, so its jump from {n(j[yrs[-2]])} to {n(j[yrs[-1]])} may not last.</li>
<li><b>2020 is unusual.</b> The state leaves out stays with a COVID-19 diagnosis.</li><li><b>Nothing is suppressed.</b> No ZIP here has 10 or fewer stays. Stay counts are rebuilt from the rate and Census population, so they are approximate.</li>
<li><b>The rates describe, they do not explain.</b> They cannot say why a ZIP is high.</li></ul>
<h2>SAS code that made the table</h2>{code('request_1_council_district.sas', 'proc sql;', 'order by p.zip, p.year;')}
<p class=c>Full program: requests/request_1_council_district.sas. Sources: Health Data NY 5q8c-d6xq; NYC Planning PLUTO 26v3; American Community Survey 2020-2024.</p>""")

# 2 ---------------------------------------------------------------
t = r2.iloc[0]; nm = lambda s: s.title().replace("Bronxcare", "BronxCare").replace("Sbh", "SBH").replace("Newyork", "NewYork").replace(" - Henry & Lucy Moses Div", ", Moses Division").replace(" - Columbia Presbyterian Center", ", Columbia")
rows = "".join(f"<tr><th>{r.rank}. {html.escape(nm(r.facility_name))}</th><td><b>{n(r.both_medicaid)}</b></td><td>{n(r.diabetes_medicaid)}</td><td>{n(r.heart_failure_medicaid)}</td><td>{n(r.both_all_payers)}</td><td>{100*r.medicaid_share:.0f}%</td></tr>" for r in r2.itertuples(index=False))
assert t.facility_id == r2.loc[r2.diabetes_medicaid.idxmax()].facility_id == r2.loc[r2.heart_failure_medicaid.idxmax()].facility_id and set(r2.region) == {"New York City"}
page("request_2_medicaid_hospitals", 2, f"BronxCare had the most Medicaid-paid diabetes and heart failure stays in 2024",
 "<b>Program manager:</b> Which hospitals had the most Medicaid-paid stays for diabetes and heart failure in 2024?",
 f"""<p>BronxCare Hospital Center had {n(t.both_medicaid)} such stays: {n(t.diabetes_medicaid)} for diabetes and {n(t.heart_failure_medicaid)} for heart failure. It was first on each list too. All ten hospitals below are in New York City. Together they had {100*r2.both_medicaid.sum()/t.state_medicaid:.0f}% of the state's {n(t.state_medicaid)}.</p>
<table><thead><tr><th>Hospital</th><th>Medicaid stays,<br>both groups</th><th>Diabetes</th><th>Heart<br>failure</th><th>Stays,<br>all payers</th><th>Medicaid<br>share</th></tr></thead><tbody>{rows}</tbody></table>
<p class=c>Adults, discharged in 2024. State totals: {n(t.state_diabetes)} diabetes and {n(t.state_heart_failure)} heart failure stays paid by Medicaid at hospitals with a published ID.</p>
<h2>How to use this</h2><ul><li><b>These are diagnosis groups, not the official preventable-stay measure.</b> They are APR-DRG 420 (diabetes) and 194 (heart failure). Some of these stays could not have been avoided.</li>
<li><b>Medicaid means the first payer listed.</b> People with both Medicare and Medicaid usually appear under Medicare, so this undercounts Medicaid members.</li>
<li><b>Big hospitals lead because they are big.</b> A high count says nothing about quality of care. Use the share column to compare payer mix.</li>
<li><b>These are stays, not people.</b> One person can have several.</li><li><b>Some rows have no hospital ID.</b> The state withholds it on some records, and they are left out here.</li></ul>
<h2>SAS code that made the table</h2>{code('request_2_medicaid_hospitals.sas', 'proc sql;', 'order by both_medicaid desc;')}
<p class=c>Full program: requests/request_2_medicaid_hospitals.sas. Source: Health Data NY sf4k-39ay, 2,196,737 discharges.</p>""")

# 3 ---------------------------------------------------------------
b = r3.set_index("year"); L = b.loc[2023]; P = b.loc[2022]
rows = "".join(f"<tr><th>{y}</th><td class=l>{str(r.version).replace('v','')}</td><td>{n(r.bronx)}</td><td>{n(r.state)}</td><td>{sg(r.bronx_change_pct) or ('first year' if y == b.index[0] else 'new version')}</td><td>{sg(r.state_change_pct)}</td><td><b>{r.bronx_oe:.2f}</b></td></tr>" for y, r in b.iterrows())
page("request_3_bronx_trend", 3, "The latest data does not show the Bronx getting better",
 "<b>Press officer:</b> Are preventable hospital stays in the Bronx getting better? We need a line for this afternoon.",
 f"""<h2>A line you can use</h2><p>“In 2023, the Bronx had {n(L.bronx)} preventable hospital stays per 100,000 adults, up {L.bronx_change_pct:.0f}% from 2022. The state rate rose {L.state_change_pct:.0f}%. The Bronx remained about {100*(L.bronx_oe-1):.0f}% above its expected rate.”</p>
<h2>What not to say</h2><p>Do not say the rate fell {100*(1-L.bronx/b.loc[2009].bronx):.0f}% since 2009, even though the published numbers are {n(b.loc[2009].bronx)} and {n(L.bronx)}. The state changed its counting software {int((r3.same_version_as_prior_year=='No').sum()-1)} times in between, so part of that drop may come from the counting.</p>
<table><thead><tr><th>Year</th><th class=l>Software<br>version</th><th>Bronx, per<br>100,000 adults</th><th>State, per<br>100,000 adults</th><th>Bronx change from<br>prior year</th><th>State<br>change</th><th>Bronx observed ÷<br>expected</th></tr></thead><tbody>{rows}</tbody></table>
<p class=c>A change is shown only when both years used the same software version.</p>
<h2>What the data can support</h2><ul><li><b>2009 to 2013:</b> one version covers these years. The Bronx rate fell {100*(1-b.loc[2013].bronx/b.loc[2009].bronx):.0f}%, and the state rate fell {100*(1-b.loc[2013].state/b.loc[2009].state):.0f}%.</li>
<li><b>The gap has lasted.</b> The Bronx was {b.bronx_oe.min():.2f} to {b.bronx_oe.max():.2f} times expected in every year. That ratio is safer to compare over time, but it is not immune to software changes.</li>
<li><b>One year is not a trend.</b> 2023 is one step up, for the Bronx and the state together.</li><li><b>No causes.</b> These data do not say why rates moved.</li></ul>
<h2>SAS code that decides what can be compared</h2>{code('request_3_bronx_trend.sas', 'data work.r3;', "else same_version_as_prior_year='No';")}
<p class=c>Full program: requests/request_3_bronx_trend.sas. Source: Health Data NY iqp6-vdi4, overall composite.</p>""",
 "section{padding-top:.4in}th,td{padding:1.1px 5px}h1{margin-bottom:.06in}h2{margin-top:.08in}p{margin-bottom:.04in}li{margin-bottom:.01in}pre{font-size:7.1pt;line-height:1.25}")
print("three pages written")
