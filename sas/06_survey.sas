/*---------------------------------------------------------------------------
  06_survey.sas   Access to care, NYC Community Health Survey 2020

  The codebook lists BOROUGH as available only with a Data Use Agreement, and
  the public file does not contain it. So the microdata are analyzed citywide
  by household poverty, and the borough figures come from the
  Health Department's own published estimates (2022). Borough is not inferred
  from the sampling strata.
---------------------------------------------------------------------------*/
proc format;
  value povf 1='Income under 200% of poverty' 2='Income 200% to 399%' 3='Income 400% or more';
run;
proc sort data=chs.chs2020_public out=work.chs; by strata; run;
title "Check: 8,781 adults, 142 variables";
proc contents data=work.chs short; run;
proc freq data=work.chs; tables imputed_povgroup3 pcp20 insured didntgetcare20 diabetes20 toldhighbp20 / missing; run;

/* All five questions were on both questionnaire versions, so the full-survey
   weight and strata apply; none carries the _q1 suffix.                       */
%macro svy(var, label);
  ods output CrossTabs=work.ct_&var OneWay=work.ow_&var;
  proc surveyfreq data=work.chs nosummary;
    strata strata; weight wt21_dual;
    tables &var / cl;
    tables imputed_povgroup3*&var / row cl;
  run;
  data work.s_&var;
    length measure $44 domain $30;
    set work.ow_&var(in=a rename=(Percent=pct StdErr=se LowerCL=lo UpperCL=hi) keep=&var Frequency Percent StdErr LowerCL UpperCL)
        work.ct_&var(in=b rename=(RowPercent=pct RowStdErr=se RowLowerCL=lo RowUpperCL=hi)
                     keep=imputed_povgroup3 &var Frequency RowPercent RowStdErr RowLowerCL RowUpperCL);
    if &var in (1,2) and se ne . ;
    measure="&label"; level=&var; 
    if a then domain='All adults'; else domain=put(imputed_povgroup3,povf.);
    if b and imputed_povgroup3=. then delete;
    n_level=Frequency;
    keep measure domain level pct se lo hi n_level;
  run;
  proc append base=work.svy_all data=work.s_&var force; run;
%mend;
proc datasets lib=work nolist; delete svy_all; quit;
%svy(pcp20,          Has a personal doctor)
%svy(insured,        Has health insurance)
%svy(didntgetcare20, Needed medical care but did not get it)
%svy(diabetes20,     Ever told they have diabetes)
%svy(toldhighbp20,   Ever told they have high blood pressure)

/* Reliability: Health Department flowchart, March 2017. Both levels of a yes/no
   question are checked and a problem in one is carried to the other.          */
proc sql;
  create table work.sv2 as
  select *, sum(n_level) as n, se/pct as rse, (hi-lo)/2 as half, hi-lo as band
  from work.svy_all group by measure, domain;
quit;
data work.sv3; set work.sv2;
  if rse>=0.5 then flagnum=ifn(band<6,1,2);
  else if rse>=0.3 or n<50 or half>10 then flagnum=1;
  else flagnum=0;
run;
proc sql;
  create table lib.survey as
  select measure, domain, n, pct, se, lo, hi, rse,
         case max(flagnum) when 0 then 'OK' when 1 then 'Interpret with caution' else 'Suppressed' end as reliability length=24, level
  from work.sv3 group by measure, domain;
  delete from lib.survey where level ne 1;
  alter table lib.survey drop level;
quit;
title "Community Health Survey 2020: weighted estimates";
proc print data=lib.survey noobs; format rse percent8.1 pct se lo hi 6.1; run;

/* Published borough estimates, 2022 (Environment and Health Data Portal, CHS) */
%macro ehdp(id, measure_id, label);
  filename js "&root/raw/ehdp_&id..json";
  libname js json;
  data work.e_&id;
    length measure $44; measure="&label";
    /* the file is a set of parallel arrays, which the engine reads as one wide row each */
    set js.alldata(where=(P1 in ('MeasureID','GeoID','GeoType','TimePeriodID','Value','CI')));
  run;
  data work.e_&id; set work.e_&id; retain idx 0; if P2=' ' then delete;
    idx=input(compress(P2,,'kd'),best8.); run;
  proc sort data=work.e_&id; by idx; run;
  proc transpose data=work.e_&id out=work.t_&id(drop=_name_ _label_); by measure idx; id P1; var Value; run;
  proc append base=work.ehdp_all data=work.t_&id(where=(MeasureID="&measure_id" and TimePeriodID='296'
    and GeoType in ('Borough','Citywide'))) force; run;
  libname js clear;
%mend;
proc datasets lib=work nolist; delete ehdp_all; quit;
%ehdp(2151, 700, Has a personal doctor)
%ehdp(2132, 672, Has health insurance)

proc sql;
  create table lib.borough_context as
  select b.borough, b.county, r.observed as pqi_rate_2023, r.expected as pqi_expected_2023, r.oe_ratio,
         d.Value as doctor_pct_2022, d.CI as doctor_ci, i.Value as insured_pct_2022, i.CI as insured_ci
  from (select distinct borough, county from lib.zip_dim where borough ne ' ') b
  left join lib.pqi_county r on r.county=b.county and r.pqi='PQI_90' and r.year=&ratio_year
  left join work.ehdp_all d on d.measure='Has a personal doctor' and d.GeoType='Borough'
       and d.GeoID=case b.county when 'Bronx' then '1' when 'Kings' then '2' when 'New York' then '3' when 'Queens' then '4' else '5' end
  left join work.ehdp_all i on i.measure='Has health insurance' and i.GeoType='Borough' and i.GeoID=d.GeoID
  order by oe_ratio desc;
  title "Borough rates beside published access estimates: context, not cause";
  select * from lib.borough_context;
quit;
title;
