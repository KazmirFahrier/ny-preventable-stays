/*---------------------------------------------------------------------------
  Request 2   Program manager: hospitals with the most Medicaid-paid adult
              stays for diabetes and heart failure, 2024
  Run after sas/run_all.sas.

  Diabetes = APR-DRG 420, heart failure = APR-DRG 194: the grouped reason for
  the stay, not the PQI definition. Medicaid = first-listed payer.
---------------------------------------------------------------------------*/
%include "&root/sas/00_setup.sas";
proc sql;
  create table work.h as
  select facility_id, facility_name, region,
         sum(medicaid and drg='420') as diabetes_medicaid,
         sum(medicaid and drg='194') as heart_failure_medicaid,
         sum(medicaid)               as both_medicaid,
         count(*)                    as both_all_payers,
         sum(medicaid)/count(*)      as medicaid_share
  from lib.stays where drg in ('420','194') and facility_id is not null
  group by facility_id, facility_name, region
  order by both_medicaid desc;
  create table work.t as
  select sum(both_medicaid) as state_medicaid, sum(diabetes_medicaid) as state_diabetes,
         sum(heart_failure_medicaid) as state_heart_failure from work.h;
quit;
data work.r2;
  if _n_=1 then set work.t;
  set work.h;
  rank=_n_;
  share_of_state=round(both_medicaid/state_medicaid,.0001);
  medicaid_share=round(medicaid_share,.0001);
  /* counts of 1 to 10 are blanked, as everywhere in this project */
  if 1<=diabetes_medicaid<=&mincell then diabetes_medicaid=.;
  if 1<=heart_failure_medicaid<=&mincell then heart_failure_medicaid=.;
  if rank<=10;
run;
title "Hospitals with the most Medicaid-paid adult stays for diabetes and heart failure, 2024";
proc print data=work.r2 noobs; run;
proc export data=work.r2 outfile="&root/exports/request_2_medicaid_hospitals.csv" dbms=csv replace; run;
title;
