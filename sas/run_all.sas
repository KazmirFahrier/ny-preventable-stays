/* run_all.sas   Runs the whole project top to bottom, one saved log per step.
   %let fetch=0; before running reuses raw files already downloaded.          */
%global root;
%let root=%sysget(HOME)/ny-preventable-stays;
options dlcreatedir; ods listing; ods noproctitle; libname mk "&root/logs"; libname mk clear;
%macro step(p);
  proc printto log="&root/logs/&p..log" print="&root/logs/&p..lst" new; run;
  %include "&root/sas/&p..sas" / source2;
  proc printto; run;
%mend;
%step(00_setup) %step(01_import) %step(02_qa) %step(03_rates) %step(04_stdrate)
%step(05_cost_payer) %step(06_survey) %step(07_suppress) %step(08_export)

/* Scan the logs: any ERROR or WARNING is listed here */
data work.scan;
  length step $32 line $120 fn $300;
  infile "&root/logs/*.log" filename=fn truncover lrecl=400;
  input line $char120.; step=scan(fn,-2,'/.');
  if line=:'ERROR' or line=:'WARNING' or index(line,'uninitialized') or index(line,'MERGE statement has more') or index(line,'Invalid data');
run;
title "Log scan: errors, warnings and suspicious notes"; proc print data=work.scan; run;
proc sql; select count(*) as problems from work.scan; quit; title;
