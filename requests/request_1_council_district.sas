/*---------------------------------------------------------------------------
  Request 1   Council office: preventable-stay rates for the district's ZIPs,
              last five years
  Run after sas/run_all.sas. DISTRICT can be changed to any of the 51.

  A ZIP belongs to the district when at least 10% of the ZIP's homes are in it
  (City Planning PLUTO tax lots, residential units). The share is printed,
  because a ZIP rate describes the whole ZIP, not only the district's part.
---------------------------------------------------------------------------*/
%include "&root/sas/00_setup.sas";
%let district=17;

filename pluto "&root/raw/pluto_council_zip.csv";
proc http out=pluto method="GET"
  url="https://data.cityofnewyork.us/resource/64uk-42ks.csv?%nrstr($select)=council,zipcode,sum(unitsres)%20as%20homes%nrstr(&$group)=council,zipcode%nrstr(&$limit)=5000";
run;
data work.pz;
  infile pluto dsd firstobs=2 truncover;
  length c_c $4 zip $10;
  input c_c $ zip $ homes :best32.;
  council=input(c_c,best4.);
  if zip ne ' ' and homes>0;
run;
proc sql;
  create table work.dz as
  select zip, council, homes, homes/sum(homes) as share_in_district
  from work.pz group by zip;
  create table work.d as select zip, share_in_district from work.dz
    where council=&district and share_in_district>=0.10;

  create table work.r1 as
  select p.zip, d.share_in_district, p.year, v.version, p.observed, p.expected, p.oe_ratio,
         f.approx_obs as approx_stays_2023, f.status as st
  from lib.pqi_zip p
  inner join work.d d on p.zip=d.zip
  inner join lib.version_by_year v on p.year=v.year
  left join lib.zip_funnel f on p.zip=f.zip and f.pqi='PQI_90' and p.year=&ratio_year
  where p.pqi='PQI_90' and p.year between &ratio_year-4 and &ratio_year
  order by p.zip, p.year;
quit;
data work.r1; set work.r1; length funnel_2023 $24;
  if year=&ratio_year then funnel_2023=put(st,fstatus.);
  share_in_district=round(share_in_district,.001); oe_ratio=round(oe_ratio,.01); drop st;
run;
title "Council District &district: preventable stays per 100,000 adults, by ZIP and year";
proc print data=work.r1 noobs; run;
proc export data=work.r1 outfile="&root/exports/request_1_district_&district..csv" dbms=csv replace; run;
title;
