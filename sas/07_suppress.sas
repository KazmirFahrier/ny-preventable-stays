/*---------------------------------------------------------------------------
  07_suppress.sas   One macro for the small-cell and reliability rules.
  Every published table goes through it before export, and every cell it
  blanks is written to lib.suppression_log.

    count 1-10 : the count and everything computed from it are blanked
    count <20  : kept, and flagged Unreliable

  %suppress(in, out, count=, vars=, id=)
    count = variable holding the number of stays
    vars  = other variables to blank when the count is suppressed
    id    = variables that name the cell, for the log
---------------------------------------------------------------------------*/
proc sql;
  create table lib.suppression_log (table_name char(32), cell char(200), rule char(40));
quit;

%macro suppress(in, out, count=, vars=, id=);
  data lib.&out(drop=table_name cell rule) work._log(keep=table_name cell rule);
    set lib.&in;
    length suppressed 3 reliability $12 table_name $32 cell $200 rule $40;
    table_name="&out"; cell=catx(' | ', of &id); rule="Count of 1 to &mincell";
    suppressed=(1<=&count<=&mincell);
    if suppressed then reliability='Suppressed';
    else if &count=. then reliability='Not tested';
    else if &count<&minrate then reliability='Unreliable';
    else reliability='OK';
    if suppressed then do;
      output work._log;
      call missing(&count %if %length(&vars) %then %do; %local i; %do i=1 %to %sysfunc(countw(&vars)); , %scan(&vars,&i) %end; %end;);
    end;
    output lib.&out;
  run;
  proc append base=lib.suppression_log data=work._log force; run;
%mend;

%suppress(cost_condition,        x_condition,        count=stays, vars=median_los median_cost mean_los mean_cost medicaid_share sum_cost medicaid_stays, id=condition)
%suppress(cost_region,           x_region,           count=stays, vars=median_los median_cost mean_los mean_cost medicaid_share sum_cost medicaid_stays, id=region)
%suppress(cost_region_condition, x_region_condition, count=stays, vars=median_los median_cost mean_los mean_cost medicaid_share sum_cost medicaid_stays, id=region condition)
%suppress(cost_payer,            x_payer,            count=stays, vars=median_los median_cost mean_los mean_cost medicaid_share sum_cost medicaid_stays, id=payer)
%suppress(cost_hospital,         x_hospital,         count=stays, vars=median_los median_cost mean_los mean_cost medicaid_share sum_cost medicaid_stays, id=facility_name)
%suppress(area_rates,            x_area_rates,       count=stays, vars=crude_rate adj_rate adj_lo adj_hi, id=area)

/* A hospital can pass on total stays while its Medicaid count is 1 to 10 */
data lib.x_hospital(drop=table_name cell rule) work._log2(keep=table_name cell rule);
  set lib.x_hospital;
  length table_name $32 cell $200 rule $40;
  if 1<=medicaid_stays<=&mincell then do;
    table_name='x_hospital'; cell=catx(' | ',facility_name,'Medicaid stays'); rule="Count of 1 to &mincell";
    output work._log2; call missing(medicaid_stays, medicaid_share);
  end;
  output lib.x_hospital;
run;
proc append base=lib.suppression_log data=work._log2 force; run;

/* ZIP funnel: rebuilt counts of 1 to 10 are blanked. The published rate and ratio
   stay, because the state itself releases them, and they carry the flag.       */
%suppress(zip_funnel, x_zip_funnel, count=approx_obs, vars=funnel_ratio, id=zip pqi)
%suppress(top10,      x_top10,      count=approx_obs, vars=funnel_ratio, id=zip pqi)

title "Suppressed cells by table";
proc freq data=lib.suppression_log; tables table_name*rule / norow nocol nopercent; run;
title;
