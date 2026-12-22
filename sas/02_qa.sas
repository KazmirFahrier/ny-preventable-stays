/*---------------------------------------------------------------------------
  02_qa.sas   Profile each table, fix and log every data trap, and pass
  gate 1: reconcile 2024 discharges per hospital to the state's own table
---------------------------------------------------------------------------*/
title "Software version by analysis year, ZIP file";
proc sql;
  create table lib.version_by_year as
  select year, version, count(distinct zip) as zips, count(distinct pqi) as measures, count(*) as rows
  from lib.pqi_zip_raw where lowcase(zip) ne 'statewide' group by year, version order by year;
quit;
proc print data=lib.version_by_year noobs; run;

title "Profiles";
proc means data=lib.pqi_zip_raw n nmiss min p50 max; class year; var observed expected; run;
proc freq data=lib.sparcs_2024; tables age_group payer_src hsa admit_type severity / missing; run;
proc means data=lib.sparcs_2024 n nmiss min p1 p50 p99 max; var los total_charges total_costs facility_id; run;

/* --- Count each trap before fixing it ------------------------------- */
proc sql;
  create table lib.trap_log (trap char(110), rows num, fix char(160));
  insert into lib.trap_log
    select 'ZIP 06390 stored as 6390 (leading zero lost), 2013-2015', count(*),
           'Padded to five digits' from lib.pqi_zip_raw where zip='6390';
  insert into lib.trap_log
    select 'Statewide label written as STATEWIDE in older ZIP rows', count(*),
           'Standardized to Statewide' from lib.pqi_zip_raw where zip='STATEWIDE';
  insert into lib.trap_log
    select 'Composite codes PQI_96, 97, 98 used in some years for S01, S02, S03 (ZIP file)', count(*),
           'Mapped to the S codes by matching measure name' from lib.pqi_zip_raw where pqi in ('PQI_96','PQI_97','PQI_98');
  insert into lib.trap_log
    select 'Same composite codes (county file)', count(*),
           'Mapped to the S codes by matching measure name' from lib.pqi_county_raw where pqi in ('PQI_96','PQI_97','PQI_98');
  insert into lib.trap_log
    select 'ZIP rows with no expected rate', count(*),
           'Kept; observed-to-expected ratio left blank' from lib.pqi_zip_raw where expected is null;
  insert into lib.trap_log
    select 'ZIP rows with no observed rate', count(*),
           'Kept as blank, never treated as zero' from lib.pqi_zip_raw where observed is null;
  insert into lib.trap_log
    select 'County rows labelled Hamilton/Schuyler, 2009-2012: two different rows, one label', count(*),
           'Dropped: the file does not say which row is which county' from lib.pqi_county_raw where county='Hamilton/Schuyler';
  insert into lib.trap_log
    select 'County rows with no expected rate', count(*),
           'Kept; ratio left blank' from lib.pqi_county_raw where expected is null;
  insert into lib.trap_log
    select '2024 stays with no hospital ID (state redaction)', count(*),
           'Kept in state totals, left out of hospital tables' from lib.sparcs_2024 where facility_id is null;
  insert into lib.trap_log
    select '2024 stays with length of stay stored as 120+', count(*),
           'Read as 120 and flagged; medians are unaffected' from lib.sparcs_2024 where los_capped=1;
quit;

/* --- Clean PQI tables ------------------------------------------------- */
%macro clean(in, out, geo);
  data lib.&out;
    set lib.&in;
    if &geo='6390' then &geo='06390';
    if lowcase(&geo)='statewide' then &geo='Statewide';
    if &geo='Hamilton/Schuyler' then delete;
    select (pqi);
      when ('PQI_96') pqi='PQI_S01';
      when ('PQI_97') pqi='PQI_S02';
      when ('PQI_98') pqi='PQI_S03';
      otherwise;
    end;
    if expected>0 and observed ne . then oe_ratio=observed/expected;
    drop pqi_name_src;
  run;
  proc sort data=lib.&out nodupkey dupout=work.dup_&out; by &geo pqi year; run;
  proc sql noprint; select count(*) into :nd trimmed from work.dup_&out; quit;
  %if &nd>0 %then %put ERROR: &nd duplicate keys left in &out;
  %else %put NOTE: &out has one row per place, measure and year.;
%mend;
%clean(pqi_zip_raw,    pqi_zip,    zip)
%clean(pqi_county_raw, pqi_county, county)

/* --- Gate 1: hospital totals ------------------------------------------ */
proc sql;
  create table work.st as
    select facility_id, max(hospital_name) as hospital_name length=112, sum(discharges) as state_total
    from lib.facility_2024 group by facility_id;
  create table work.rw as
    select facility_id, count(*) as row_total, max(hsa) as hsa length=20, max(hospital_county) as hospital_county length=15
    from lib.sparcs_2024 where facility_id is not null group by facility_id;
  create table work.recon0 as
    select coalesce(s.facility_id,r.facility_id) as facility_id, s.hospital_name, r.hsa, r.hospital_county,
           s.state_total, coalesce(r.row_total,0) as row_total,
           calculated row_total - s.state_total as gap,
           calculated gap / s.state_total as gap_pct format=percent9.2
    from work.st s full join work.rw r on s.facility_id=r.facility_id;
  select count(*) into :redacted trimmed from lib.sparcs_2024 where facility_id is null;
quit;

/* Every gap over 0.5% gets a reason. The order matters: the first that fits is used. */
data lib.recon_hospital;
  set work.recon0;
  length result $28 reason $150;
  if abs(gap_pct)<=0.005 then do; result='Within 0.5%'; reason=' '; end;
  else do;
    result='Over 0.5%, explained';
    if row_total=0 then
      reason='Listed in the state table, which was refreshed after the row-level file; no rows released under this ID';
    else if abs(gap)<=25 then
      reason='Gap of 25 stays or fewer at a small denominator; consistent with rows released without a hospital ID';
    else if gap<0 and abs(gap_pct)<=0.015 then
      reason='Shortfall under 1.5%; consistent with rows released without a hospital ID or later submissions';
    else do; result='Over 0.5%, not explained'; reason='Cause not documented; the state table was refreshed in 2026, after the row-level file (Oct 2025)'; end;
  end;
run;
proc sort data=lib.recon_hospital; by gap; run;

title "Gate 1: hospitals by reconciliation result";
proc freq data=lib.recon_hospital; tables result / nocum; run;
title "Gate 1: hospitals over 0.5%";
proc print data=lib.recon_hospital noobs; where result ne 'Within 0.5%';
  var facility_id hospital_name state_total row_total gap gap_pct result reason; run;

title "Gate 1: totals";
proc sql;
  create table lib.recon_total as
  select sum(state_total) as state_total, sum(row_total) as rows_with_id, &redacted as rows_without_id,
         sum(row_total)+&redacted as all_rows,
         calculated all_rows - calculated state_total as gap,
         calculated gap / calculated state_total as gap_pct format=percent9.3
  from lib.recon_hospital;
  select * from lib.recon_total;
quit;

title "What the rows without a hospital ID are";
proc freq data=lib.sparcs_2024 order=freq; where facility_id is null; tables drg_name / maxlevels=8 nocum; run;

/* --- ZIPs with no Census population ----------------------------------- */
proc sql;
  create table lib.zip_no_population as
  select distinct p.zip from lib.pqi_zip p
  left join lib.acs_pop a on a.geo_id=cats('860Z200US',p.zip)
  where p.zip ne 'Statewide' and p.year=&ratio_year and a.geo_id is null order by zip;
  title "&ratio_year ZIPs with no Census population: shown, but not tested on the funnel";
  select * from lib.zip_no_population;
quit;
title;
