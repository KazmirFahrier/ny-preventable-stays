# Data sources

All files were read on December 21, 2026. Raw files are not committed; `sas/01_import.sas` downloads them.

| Data | Publisher and ID | Used for |
| :- | :- | :- |
| Adult PQI by ZIP, 2009-2023 | Health Data NY `5q8c-d6xq`, 396,106 rows | Ratios, funnel limits, trends |
| Adult PQI by county, 2009-2023 | Health Data NY `iqp6-vdi4`, 16,128 rows | County scorecard, borough rates |
| Inpatient discharges 2024 (SPARCS de-identified) | Health Data NY `sf4k-39ay`, 2,196,737 rows, 15 of 33 columns | Length of stay, cost, payer |
| Inpatient discharges by facility | Health Data NY `ivw2-k53g`, 2024 rows | Reconciliation |
| ACS 2020-2024, table B01001 | U.S. Census Bureau, table-based summary file | Adult population by age |
| 2020 ZCTA to county relationship file | U.S. Census Bureau | ZIP to county |
| Community Health Survey 2020, public use file | NYC Health Department | Citywide access estimates |
| Published CHS borough estimates, 2022 | NYC Environment and Health Data Portal, indicators 2151 and 2132 | Borough access context |
| PLUTO 26v3 | NYC Planning, NYC Open Data `64uk-42ks` | Share of each ZIP's homes in a council district |
| 2020 cartographic boundary files, ZIP and county | U.S. Census Bureau | Map shapes |
| 2000 US standard population, single ages | SEER / Census P25-1130 | Age adjustment |

## Rules taken from the sources

- **The dashboards and the workbook leave counts of 1 to 10 blank.** SPARCS Mandatory Publication Guidelines (August 2025) point users to the
  CMS cell-size policy. Those guidelines bind people who obtain restricted SPARCS files; this project uses only
  public files and borrows the 1 to 10 cut-off by choice. It does not claim to meet the full policy, because it keeps
  the rates that the state publishes. With restricted data, blank cells alone would not be enough.
- **Fewer than 20 events is flagged unreliable.** New York State Department of Health, "Rates Based on Small Numbers".
- **Survey estimates** follow the NYC Health Department's reliability flowchart (March 2017): relative standard
  error, sample size and confidence interval width, checked on both levels of each yes/no question.
- **ZIP rates divide by ZIP population.** The dataset overview (November 2025) says so. ZIPs under 20 people were left
  out through 2022, and ZIPs under 200 people from 2023. The file has 1,565 ZIPs in 2022 and 1,490 in 2023, so do not
  compare counts of ZIPs across those two years.

## Known problems in the sources

- **Expected rates by ZIP for 2014 look wrong.** In 15 of the 16 current measures they do not line up with the expected
  rates for 2013 or 2015. Asthma at ages 18 to 39 is the exception. For the overall measure, the Bronx ZIPs added up give
  a ratio of 0.76, and the state's county file gives 1.44. The Bronx's observed rates for 2014 agree in the two files,
  so the fault is in the expected rates. Ratios by ZIP for 2014 should not be used. They are blank in the Tableau data file. County ratios and all 2023 results are not affected.
- **Two ZIPs have no population estimate.** The Census Bureau withheld the 2020-2024 estimates for Brentwood (11717) and
  Wyandanch (11798) after a problem with some 2020 interviews
  ([ACS errata 148](https://www.census.gov/programs-surveys/acs/technical-documentation/errata/148.html)). Their rates are
  shown, but they could not be tested on the funnel.
