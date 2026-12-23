# Preventable NY

**The Bronx had 39% more preventable hospital stays than expected in 2023. Brooklyn had 15% fewer.**

[![Animation of the Tableau atlas: the state map, a New York City view, the list of 16 measures, a ZIP trend on hover, and the funnel and county charts.](docs/images/atlas.gif)](https://public.tableau.com/views/PreventableNY/ZIPatlas)

**[Open the interactive ZIP atlas on Tableau Public](https://public.tableau.com/views/PreventableNY/ZIPatlas)** and look up any ZIP code.

Some hospital stays can often be avoided with good care outside the hospital: diabetes complications, asthma, heart failure, high blood pressure, pneumonia and urinary infections. This project measures where they happen in New York State, for every ZIP code and county, from public data. It also shows which differences are too small to trust.

Start with the [four-page data brief](brief/preventable_ny_brief.pdf).

## What the data shows

![Map of New York ZIP codes colored by observed divided by expected preventable stays, 2023. High ratios cluster in the Bronx and several upstate cities.](docs/images/map.png)

- **The gap is wide.** Counties ranged from 0.53 times their expected rate (Tompkins) to 1.73 times (Cortland) in 2023. The state had 1,105 stays per 100,000 adults.
- **Few ZIPs clearly stand out.** 151 of 1,490 ZIPs had at least 1.5 times the expected stays, but only 35 pass a strict test that allows for chance and for ordinary differences between places. 14 of the 35 are in the Bronx.
- **Age does not explain the Bronx.** With age taken into account, its 2024 rate was 1.8 times that of the next-highest area.
- **These stays are costly.** Seven related diagnosis groups made up 179,746 adult stays in 2024, with an estimated hospital cost of $3.4 billion. Medicaid was the first payer for 20%.
- **There is no single 15-year trend.** The state changed its counting software 7 times between 2009 and 2023. Every chart here breaks at those points.

## What is in this repository

| Piece | What it does | Tool |
| :- | :- | :- |
| [Data brief](brief/preventable_ny_brief.pdf) | Four pages: findings, map, boroughs, methods | SAS results, Python charts |
| [Analysis programs](sas) | Import, checks, rates, age adjustment, survey estimates, small-number rules, exports | SAS |
| [Run logs](logs) | The saved log of every program, with no errors or warnings | SAS |
| [ZIP atlas](https://public.tableau.com/views/PreventableNY/ZIPatlas) ([data files](tableau)) | Map of 16 measures with a ZIP lookup, a funnel chart for chance, county trends and a methods page | Tableau |
| [Scorecard](powerbi/preventable_ny_scorecard.pdf) ([project files](powerbi)) | Counties, hospitals with drill-through, data quality, one security role per region | Power BI |
| [Request workbook](excel/preventable_ny_requests.xlsx) | Pick a borough, county or ZIP and get a ready answer and a one-page profile. Pivot tables with slicers; refreshes from the SAS files | Excel, Power Query |
| [Three data requests](requests) | A council office, a program manager and a press officer each ask a question. Each gets one page with the answer, the code and the caveats | SAS |
| [Exports](exports) | The only source of numbers for every chart, page and dashboard | CSV from SAS |

![Animation of the Power BI scorecard: county table, hospital costs and data quality pages.](docs/images/scorecard.gif)

The three answers: [District 17 ZIP codes](requests/request_1_council_district.pdf), [Medicaid stays by hospital](requests/request_2_medicaid_hospitals.pdf) and [is the Bronx getting better?](requests/request_3_bronx_trend.pdf)

## How the numbers were checked

- **Against the state's own totals.** The file of 2,196,737 discharges is 0.06% below the state's facility table. Of 213 hospitals, 126 match within 0.5%. Another 79 have a larger gap with a likely reason, and [8 have a gap I could not explain](exports/qa_hospital_reconciliation.csv).
- **Against a second build.** I rebuilt the main tables in Python and compared them with SAS. They agree except for rounding, 7 of 23,634 borderline labels, and the county assigned to two ZIPs.
- **Excel.** All 23,634 ZIP rows and 15,728 county rows in the workbook equal the SAS files. A changed file flowed through every tab on Refresh All.
- **Across tools.** The rates and ratios of 10 ZIPs and 10 counties, read back from Excel and the Tableau data, [compared with SAS](docs/cross_tool_check.csv). The 10 counties were read back from Power BI too. All 20 rates are equal. 18 ratios are equal and 2 differ by 0.01 from rounding.
- **Security roles.** Each of the 8 Power BI region roles [returns exactly the SAS total for its region](powerbi/role_test.csv).
- **Traps in the source files.** Codes that change between years, a lost leading zero, lengths of stay stored as "120 +" and more are [logged with their fixes](exports/qa_trap_log.csv).

## Methods in brief

- **Observed ÷ expected.** The state publishes both rates. Its expected rate accounts for age, sex, and race and ethnicity.
- **Funnel limits.** Two separate tests, each at 95% and 99.8%. The chance-only limits are exact Poisson limits. The widened limits use a z score on the square-root scale, divided by the square root of an overdispersion factor (Spiegelhalter's method, factor 5.6 for the overall measure).
- **Age adjustment.** Direct method, `PROC STDRATE`, 2000 US standard population.
- **Survey estimates.** `PROC SURVEYFREQ` with the survey's strata and weights, checked against the NYC Health Department's reliability rules.
- **Small numbers.** The dashboards and the workbook leave counts of 1 to 10 blank and label them "Suppressed". Rates based on fewer than 20 stays are marked unreliable. The blanks are a caution for readers, not privacy protection: the project uses only public data and keeps the rates that the state publishes. [Log of blank cells](exports/qa_suppression_log.csv).

## Limits

- **ZIP stay counts are approximate.** They are rebuilt from published rates and Census population. Added up, they give a state rate 0.9% above the published one.
- **The seven diagnosis groups are not the official measure.** The official one uses diagnosis codes that the public file leaves out.
- **The list of 35 ZIPs depends on the method.** The overdispersion factor is estimated after pulling in the most extreme 10% of ZIPs at each end. With 5% the list has 25 ZIPs, and with 20% it has 71. Adding the extra spread to the limits, in place of multiplying by it, gives 27 ZIPs, 5 of them in the Bronx. Read the 35 as a shortlist. The Bronx's own ratio of 1.39 does not depend on this choice.
- **The ratio is not the whole gap.** The expected rate already allows for race and ethnicity, so the ratio can hide part of a gap that is linked to them. The Bronx rate was 1.70 times the state rate in 2023, against a ratio of 1.39.
- **Do not use ZIP ratios for 2014.** The state's expected rates by ZIP for that year do not fit the years around them. Added up, the Bronx ZIPs give a ratio of 0.76, and the state's county file gives 1.44. The Tableau data file leaves these ratios blank. The exports and the Excel workbook still hold them. [More in the source notes](docs/SOURCES.md#known-problems-in-the-sources).
- **Costs are estimates.** They are charges times each hospital's cost ratio, not what anyone paid. One ratio looks too high: BronxCare's estimated cost is 1.77 times its charges. If its stays cost the same as those at other New York City hospitals, the $3.39 billion total would be about $3.29 billion.
- **Places are approximate.** Each ZIP is assigned to the county that holds most of its land, and in the 2024 records each 3-digit ZIP is assigned to one area. For rates, a region is where patients live. For hospital tables, it is where the hospital is.
- **The project describes. It does not explain.** Nothing here shows why a rate is high.

## Run it yourself

1. Open a free [SAS OnDemand for Academics](https://welcome.oda.sas.com/) account and upload `sas/` and `requests/` to a folder named `ny-preventable-stays` in your home folder.
2. Run `sas/run_all.sas`. It downloads the data and writes the exports and logs. Then run the three programs in `requests/`.
3. For the workbook, set the folder in cell C5 of its first tab and choose Data > Refresh All. [This script](excel/build_workbook.ps1) builds it from scratch.
4. To see the scorecard, open `powerbi/PreventableNY.pbip` in Power BI Desktop and set the `DataFolder` parameter to your `exports` folder, ending with a backslash.

Data sources and the rules taken from them are in [docs/SOURCES.md](docs/SOURCES.md).

---

Independent work on public data. Not a product of, or endorsed by, any government agency.
