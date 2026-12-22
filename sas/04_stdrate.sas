/*---------------------------------------------------------------------------
  04_stdrate.sas   Age-adjusted 2024 hospital stay rates, adults, by the
  patient's area: five boroughs and seven upstate/suburban regions

  Numerator   : stays in seven diagnosis groups (approximation, NOT the PQI)
  Denominator : ACS 2020-2024 adults, summed from ZIP areas by 3-digit ZIP
  Standard    : 2000 US standard population, direct method (PROC STDRATE)
---------------------------------------------------------------------------*/
/* 3-digit ZIP -> area, by where most of its adults live */
proc sql;
  create table work.z3 as
  select substr(zip,1,3) as zip3 length=3,
         case when borough ne ' ' then borough else region end as area length=20,
         sum(pop18) as p
  from lib.zip_dim where has_population=1
  group by 1,2 order by zip3, p desc;
quit;
data lib.zip3_area; set work.z3; by zip3; if first.zip3; drop p; run;

/* Census publishes no ZIP-area table for 11717 and 11798. The state total less
   the sum of all ZIP areas gives their adults; both are in Suffolk County.    */
proc sql noprint;
  create table work.areapop0 as
  select a.area, sum(z.a18_29) as g1, sum(z.a30_49) as g2, sum(z.a50_69) as g3, sum(z.a70) as g4
  from lib.zip_dim z inner join lib.zip3_area a on substr(z.zip,1,3)=a.zip3
  where z.has_population=1 group by a.area;
  create table work.gap as
  select s.a18_29-t.g1 as g1, s.a30_49-t.g2 as g2, s.a50_69-t.g3 as g3, s.a70-t.g4 as g4
  from lib.acs_pop(where=(geo_id='0400000US36')) s,
       (select sum(a18_29) as g1, sum(a30_49) as g2, sum(a50_69) as g3, sum(a70) as g4 from lib.zip_dim where has_population=1) t;
quit;
data work.areapop;
  if _n_=1 then set work.gap(rename=(g1=r1 g2=r2 g3=r3 g4=r4));
  set work.areapop0;
  array g{4} g1-g4; array r{4} r1-r4;
  length age_group $11;
  do i=1 to 4;
    age_group=choosec(i,'18-29','30-49','50-69','70 or Older');
    pop=g{i}; if area='Long Island' then pop+r{i};
    output;
  end;
  keep area age_group pop;
run;

/* 2000 US standard population, single years of age (SEER/Census P25-1130), summed */
data lib.std2000;
  length age_group $11;
  input age_group $ 1-11 pop comma15.;
  datalines;
18-29       43,980,495
30-49       83,976,348
50-69       50,595,805
70 or Older 25,299,540
;
run;

proc sql;
  create table work.num as
  select a.area, s.age_group, count(*) as stays
  from lib.sparcs_2024 s inner join lib.zip3_area a on s.zip3=a.zip3
  where s.drg in (&drgs) and s.age_group ne '0-17'
  group by a.area, s.age_group;
  create table lib.area_age as
  select p.area, p.age_group, coalesce(n.stays,0) as stays, p.pop
  from work.areapop p left join work.num n on p.area=n.area and p.age_group=n.age_group
  order by area, age_group;
  create table lib.stays_not_placed as
  select case when zip3='OOS' then 'Out of state' when zip3=' ' then 'ZIP blank (state redaction)' else 'ZIP3 not matched' end as reason length=30,
         count(*) as stays
  from lib.sparcs_2024 where drg in (&drgs) and age_group ne '0-17' and zip3 not in (select zip3 from lib.zip3_area)
  group by 1;
quit;

title "Age-adjusted 2024 stays per 100,000 adults, seven diagnosis groups (approximation, not the PQI)";
ods output StdRate=work.sr;
proc stdrate data=lib.area_age refdata=lib.std2000 method=direct stat=rate(mult=100000) plots=none;
  by area;
  population event=stays total=pop;
  reference total=pop;
  strata age_group;
run;
proc print data=work.sr noobs; run;
proc sql;
  create table lib.area_rates as
  select r.area, t.stays, t.pop as adults, 1e5*t.stays/t.pop as crude_rate, r.StdRate as adj_rate,
         r.LowerCL as adj_lo, r.UpperCL as adj_hi
  from work.sr r inner join
       (select area, sum(stays) as stays, sum(pop) as pop from lib.area_age group by area) t on r.area=t.area
  order by adj_rate desc;
  select * from lib.area_rates;
  select * from lib.stays_not_placed;
quit;
title;
