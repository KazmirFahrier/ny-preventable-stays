/*---------------------------------------------------------------------------
  Request 3   Press officer: is the Bronx getting better?
  Run after sas/run_all.sas.

  The state recalculates rates with new AHRQ software in most years. A change
  is computed only between years that share one software version.
---------------------------------------------------------------------------*/
%include "&root/sas/00_setup.sas";
proc sql;
  create table work.b as
  select b.year, v.version, b.observed as bronx, b.expected as bronx_expected, b.oe_ratio as bronx_oe, s.observed as state
  from lib.pqi_county b
  inner join lib.pqi_county s on s.county='Statewide' and s.pqi=b.pqi and s.year=b.year
  inner join lib.version_by_year v on v.year=b.year
  where b.county='Bronx' and b.pqi='PQI_90' order by b.year;
quit;
data work.r3; set work.b;
  length same_version_as_prior_year $3;
  pb=lag(bronx); ps=lag(state); pv=lag(version); po=lag(bronx_oe);
  if _n_>1 and version=pv then do;
    same_version_as_prior_year='Yes';
    bronx_change_pct=round(100*(bronx/pb-1),.1);
    state_change_pct=round(100*(state/ps-1),.1);
    oe_change=round(bronx_oe-po,.01);
  end;
  else same_version_as_prior_year='No';
  bronx_to_state=round(bronx/state,.01);
  bronx_oe=round(bronx_oe,.01);
  drop pb ps pv po;
run;
title "Bronx preventable stays per 100,000 adults, with changes only inside one software version";
proc print data=work.r3 noobs; run;
proc export data=work.r3 outfile="&root/exports/request_3_bronx_trend.csv" dbms=csv replace; run;
title;
