/*---------------------------------------------------------------------------
  08_export.sas   CSVs for Tableau, Power BI and Excel; ODS EXCEL tables
  Model tables (fact_stays_2024) are plain aggregates of a public row-level
  file; the reports built on them apply the 1-to-10 rule at display time.
---------------------------------------------------------------------------*/
proc sql;
  create table lib.dim_measure as
  select distinct pqi, put(pqi,$pqiname.) as measure length=44,
         case when pqi in ('PQI_90','PQI_91','PQI_92','PQI_S01','PQI_S02','PQI_S03') then 'Composite' else 'Single condition' end as measure_type length=18,
         case pqi when 'PQI_05' then '40 and over' when 'PQI_15' then '18 to 39' else '18 and over' end as age_base length=12,
         case when pqi in ('PQI_10','PQI_13') then 0 else 1 end as in_latest_year
  from lib.pqi_zip order by pqi;

  create table lib.dim_year as
  select year, version, zips, measures from lib.version_by_year order by year;
quit;
data lib.dim_year; set lib.dim_year;
  length note $120 prev $8;
  prev=lag(version);
  new_version=(_n_>1 and version ne prev);
  retain version_segment 0; if _n_=1 or new_version then version_segment+1;
  /* 2015 and 2020 keep their version-pair neighbours but cover unusual periods */
  if year=2015 then note='Covers Oct 2014 to Sep 2015, before the ICD-10 change';
  if year=2020 then note='Stays with a COVID-19 diagnosis excluded';
  if year=2023 then note='ZIPs with fewer than 200 people removed';
  drop prev;
run;

data lib.dim_zip;
  merge lib.pqi_zip(keep=zip in=p) lib.zip_dim; by zip; if first.zip and p and zip ne 'Statewide';
  if region=' ' then region='Unassigned'; if county=' ' then county='Unassigned';
  keep zip county region borough pop18;
run;
proc sql;
  create table lib.fact_pqi_zip as
  select p.zip, p.year, p.pqi, round(p.observed,.01) as observed, round(p.expected,.01) as expected, round(p.oe_ratio,.001) as oe_ratio
  from lib.pqi_zip p order by zip, pqi, year;
  create table lib.fact_pqi_county as
  select p.county, put(p.county,$region.) as region length=20, put(p.county,$borough.) as borough length=14, p.year, p.pqi,
         round(p.observed,.01) as observed, round(p.expected,.01) as expected, round(p.oe_ratio,.001) as oe_ratio
  from lib.pqi_county p order by county, pqi, year;
  create table lib.dim_hospital as
  select facility_id, max(facility_name) as hospital length=112, max(put(tranwrd(hospital_county,'Saint','St'),$20.)) as county length=20,
         put(calculated county,$region.) as region length=20
  from lib.sparcs_2024 where facility_id is not null group by facility_id;
  create table lib.fact_stays_2024 as
  select coalesce(facility_id,0) as facility_id, drg, condition, payer, age_group, stays, los_days, round(cost,1) as cost, round(charges,1) as charges
  from lib.fact_stays;
  insert into lib.dim_hospital values (0,'Hospital withheld by the state','Unassigned','Unassigned');
quit;

data work.zf; set lib.x_zip_funnel;
  length funnel_result funnel_result_adj $24;
  funnel_result=put(status,fstatus.); funnel_result_adj=put(status_adj,fstatus.);
  if approx_exp ne . then approx_exp=round(approx_exp,.01);
  array l{*} funnel_ratio lo998 lo95 hi95 hi998 phi oe_ratio; do i=1 to dim(l); if l{i} ne . then l{i}=round(l{i},.0001); end;
  measure=put(pqi,$pqiname.);
  keep zip county region borough pqi measure observed expected oe_ratio pop approx_obs approx_exp funnel_ratio lo998 lo95 hi95 hi998
       phi funnel_result funnel_result_adj suppressed reliability;
run;

/* percentages leave SAS as plain numbers, not formatted text */
data work.recon_h; set lib.recon_hospital; gap_pct=round(gap_pct,.00001); format gap_pct; run;
data work.recon_t; set lib.recon_total;    gap_pct=round(gap_pct,.000001); format gap_pct; run;
data work.ccheck;  set lib.count_check;    difference=round(difference,.00001); format difference; run;

%to_csv(lib.dim_measure,     dim_measure)
%to_csv(lib.dim_year,        dim_year)
%to_csv(lib.dim_zip,         dim_zip)
%to_csv(lib.dim_hospital,    dim_hospital)
%to_csv(lib.fact_pqi_zip,    fact_pqi_zip)
%to_csv(lib.fact_pqi_county, fact_pqi_county)
%to_csv(lib.fact_stays_2024, fact_stays_2024)
%to_csv(work.zf,             zip_funnel_2023)
%to_csv(lib.x_condition,     cost_by_condition)
%to_csv(lib.x_region,        cost_by_region)
%to_csv(lib.x_region_condition, cost_by_region_condition)
%to_csv(lib.x_payer,         cost_by_payer)
%to_csv(lib.x_hospital,      cost_by_hospital)
%to_csv(lib.cost_all,        cost_all)
%to_csv(lib.x_area_rates,    area_rates_2024)
%to_csv(lib.stays_not_placed, stays_not_placed)
%to_csv(lib.survey,          survey_2020)
%to_csv(lib.borough_context, borough_context)
%to_csv(work.recon_h,  qa_hospital_reconciliation)
%to_csv(work.recon_t,     qa_reconciliation_total)
%to_csv(lib.trap_log,        qa_trap_log)
%to_csv(lib.version_by_year, qa_version_by_year)
%to_csv(lib.zip_no_population, qa_zip_no_population)
%to_csv(work.ccheck,     qa_count_check)
%to_csv(lib.suppression_log, qa_suppression_log)
%to_csv(lib.x_top10,           top10_rates_2023)

/* Row counts of every export, so the reports can prove they loaded it all */
proc sql;
  create table work.rc as select lowcase(memname) as table_name length=32, nobs as rows from dictionary.tables
  where libname='LIB' and memtype='DATA' order by 1;
quit;
%to_csv(work.rc, qa_row_counts)

ods excel file="&out/ny_preventable_stays_tables.xlsx" options(sheet_interval='proc' embedded_titles='yes' frozen_headers='on' autofilter='all');
%macro sheet(ds, name, ttl);
  ods excel options(sheet_name="&name"); title "&ttl"; proc print data=&ds noobs; run;
%mend;
%sheet(lib.x_area_rates,   Area rates,   Age-adjusted 2024 stays in seven diagnosis groups: approximation not the PQI)
%sheet(lib.x_condition,    By condition, 2024 stays by diagnosis group: approximation not the PQI)
%sheet(lib.x_region,       By region,    2024 stays by hospital region: approximation not the PQI)
%sheet(lib.x_payer,        By payer,     2024 stays by first-listed payer: approximation not the PQI)
%sheet(lib.borough_context,Boroughs,     Borough rates beside published access estimates: context not cause)
%sheet(lib.survey,         Survey,       Community Health Survey 2020: weighted estimates)
%sheet(lib.recon_hospital, Gate 1,       Hospital totals against the state facility table)
%sheet(lib.trap_log,       Data traps,   Data traps found and fixed)
ods excel close;
title;
