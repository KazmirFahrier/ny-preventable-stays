/*---------------------------------------------------------------------------
  05_cost_payer.sas   Length of stay, cost and payer for the seven groups

  APR-DRG 139 other pneumonia, 140 COPD, 141 asthma, 194 heart failure,
  199 hypertension, 420 diabetes, 463 kidney and urinary tract infections.
  This is an APPROXIMATION of preventable stays. The PQI definition works from
  diagnosis codes and exclusions that the public file does not carry.
  Costs are charges x each hospital's audited 2021 cost-to-charge ratio.
---------------------------------------------------------------------------*/
data lib.stays;
  set lib.sparcs_2024;
  where drg in (&drgs) and age_group ne '0-17';
  length condition $34 payer $12 region $20;
  condition=put(drg,$drggrp.);
  payer=put(payer_src,$payer.);
  medicaid=(payer='Medicaid');
  if hospital_county='Saint Lawrence' then hospital_county='St Lawrence';
  region=put(hospital_county,$region.);
run;

%macro summarize(by, out);
  proc means data=lib.stays noprint nway;
    class &by;
    var los total_costs total_charges medicaid;
    output out=lib.&out(drop=_type_ rename=(_freq_=stays))
      median(los total_costs)=median_los median_cost mean(los total_costs medicaid)=mean_los mean_cost medicaid_share
      sum(total_costs)=sum_cost sum(medicaid)=medicaid_stays;
  run;
%mend;
%summarize(condition,        cost_condition)
%summarize(region,           cost_region)
%summarize(region condition, cost_region_condition)
%summarize(payer,            cost_payer)
%summarize(facility_id facility_name region, cost_hospital)

proc means data=lib.stays noprint;
  var los total_costs medicaid;
  output out=lib.cost_all(drop=_type_ rename=(_freq_=stays)) median(los total_costs)=median_los median_cost
    mean(los total_costs medicaid)=mean_los mean_cost medicaid_share sum(total_costs)=sum_cost sum(medicaid)=medicaid_stays;
run;
title "2024 adult stays in seven diagnosis groups (approximation, not the PQI)";
proc print data=lib.cost_all noobs; run;
proc print data=lib.cost_condition noobs; run;
proc print data=lib.cost_region noobs; run;
proc print data=lib.cost_payer noobs; run;

/* Model table for Power BI and Excel */
proc sql;
  create table lib.fact_stays as
  select facility_id, drg, condition, payer, age_group, count(*) as stays, sum(los) as los_days,
         sum(total_costs) as cost, sum(total_charges) as charges
  from lib.stays group by facility_id, drg, condition, payer, age_group;
quit;
title;
