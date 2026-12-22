/*---------------------------------------------------------------------------
  03_rates.sas   Observed-to-expected ratios for every ZIP and county, and
  exact Poisson funnel limits for the latest year

  The PQI files hold rates, not counts. Counts are rebuilt as
  rate x ACS adult population / 100,000 and are approximate everywhere.
  Each measure uses its own age base: 40+ for PQI_05, 18-39 for PQI_15,
  18+ for the rest.
---------------------------------------------------------------------------*/
proc sql;
  create table work.zpop as
  select substr(a.geo_id,10) as zip length=10, c.county length=20,
         a.pop18, a.pop18_39, a.pop40, a.a18_29, a.a30_49, a.a50_69, a.a70
  from lib.acs_pop a inner join lib.zcta_county c on substr(a.geo_id,10)=c.zip
  where a.geo_id like '860Z200US%';
quit;
data lib.zip_dim;
  merge lib.zcta_county(in=c) work.zpop(in=p);
  by zip;
  length region $20 borough $14;
  region=put(county,$region.); borough=put(county,$borough.);
  has_population=(p=1);
run;

proc sort data=lib.pqi_zip out=work.f; by zip; where year=&ratio_year and zip ne 'Statewide'; run;
data lib.zip_funnel;
  merge work.f(in=a) lib.zip_dim(keep=zip county region borough pop18 pop18_39 pop40);
  by zip; if a;
  select (pqi);
    when ('PQI_05') pop=pop40;
    when ('PQI_15') pop=pop18_39;
    otherwise       pop=pop18;
  end;
  if pop ne . and observed ne . then approx_obs=round(observed*pop/1e5);
  if pop ne . and expected ne . then approx_exp=expected*pop/1e5;
  if approx_exp>0 and approx_obs ne . then do;
    funnel_ratio=approx_obs/approx_exp;
    lo998=quantile('POISSON',0.001,approx_exp)/approx_exp;
    lo95 =quantile('POISSON',0.025,approx_exp)/approx_exp;
    hi95 =quantile('POISSON',0.975,approx_exp)/approx_exp;
    hi998=quantile('POISSON',0.999,approx_exp)/approx_exp;
    if      funnel_ratio>hi998 then status=1;
    else if funnel_ratio<lo998 then status=5;
    else if funnel_ratio>hi95  then status=2;
    else if funnel_ratio<lo95  then status=4;
    else status=3;
    z=2*sqrt(approx_exp)*(sqrt(funnel_ratio)-1);
  end;
  else status=9;
  length sample_note $36;
  if approx_obs=. then sample_note='Not tested: no Census population';
  else if approx_obs<&minrate then sample_note="Unreliable: fewer than &minrate stays";
  else sample_note='OK';
  format status fstatus.;
run;

/* ZIPs vary more than pure chance allows, so the limits are repeated with a
   multiplicative overdispersion factor (Spiegelhalter 2005): z scores are
   winsorized at the 10th and 90th percentiles, phi is their mean square.     */
proc sort data=lib.zip_funnel; by pqi; run;
proc univariate data=lib.zip_funnel noprint; by pqi; var z;
  output out=work.q pctlpts=10 90 pctlpre=p; run;
data work.w; merge lib.zip_funnel(keep=pqi z where=(z ne .)) work.q; by pqi; z2=min(max(z,p10),p90)**2; run;
proc means data=work.w noprint; by pqi; var z2; output out=work.phi(drop=_type_ _freq_) mean=phi n=zips_tested; run;
data lib.zip_funnel;
  merge lib.zip_funnel work.phi; by pqi;
  phi=max(phi,1);
  if z ne . then do;
    z_adj=z/sqrt(phi);
    if      z_adj> 3.0902 then status_adj=1;
    else if z_adj<-3.0902 then status_adj=5;
    else if z_adj> 1.9600 then status_adj=2;
    else if z_adj<-1.9600 then status_adj=4;
    else status_adj=3;
  end;
  else status_adj=9;
  format status_adj fstatus.;
run;

title "Overall composite, &ratio_year: ZIPs by funnel result, exact limits and widened limits";
proc freq data=lib.zip_funnel; where pqi='PQI_90'; tables status status_adj status*status_adj / norow nocol nopercent; run;
title "Overdispersion factor by measure";
proc print data=work.phi noobs; run;

title "Do rebuilt counts add back up to the state rate?";
proc sql;
  create table lib.count_check as
  select sum(approx_obs) as approx_stays, sum(pop18) as adults, 1e5*sum(approx_obs)/sum(pop18) as rebuilt_rate,
         (select observed from lib.pqi_zip where zip='Statewide' and pqi='PQI_90' and year=&ratio_year) as published_rate,
         calculated rebuilt_rate/calculated published_rate-1 as difference format=percent8.2
  from lib.zip_funnel where pqi='PQI_90' and approx_obs ne .;
  select * from lib.count_check;
quit;

title "The ten highest rates, tested";
proc sort data=lib.zip_funnel out=work.top; where pqi='PQI_90'; by descending observed; run;
data lib.top10; set work.top(obs=10); run;
proc print data=lib.top10 noobs; var zip county observed oe_ratio pop18 status status_adj sample_note; run;
title;
