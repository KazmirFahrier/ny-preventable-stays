/*---------------------------------------------------------------------------
  01_import.sas   Download each public file from its publisher and read it
  with explicit informats. Nothing is guessed. Set FETCH=0 to reuse files
  already in the raw folder.
---------------------------------------------------------------------------*/
%global fetch;
%macro set_fetch; %if %superq(fetch)= %then %let fetch=1; %mend;
%set_fetch

%macro get(url, file);
  filename dl "&root/raw/&file";
  proc http url="&url" method="GET" out=dl; run;
  %if &SYS_PROCHTTP_STATUS_CODE ne 200 %then
    %put ERROR: &file returned HTTP &SYS_PROCHTTP_STATUS_CODE;
  %else %put NOTE: &file downloaded.;
  filename dl clear;
%mend;

%macro fetch_all;
  %local soda cols off;
  %let soda=https://health.data.ny.gov/resource;
  %let cols=%str(health_service_area,hospital_county,permanent_facility_id,facility_name,age_group,zip_code,gender,length_of_stay,type_of_admission,apr_drg_code,apr_drg_description,apr_severity_of_illness_code,payment_typology_1,total_charges,total_costs);
  %get(%nrstr(https://health.data.ny.gov/resource/5q8c-d6xq.csv?$limit=1000000&$order=:id), pqi_zip.csv)
  %get(%nrstr(https://health.data.ny.gov/resource/iqp6-vdi4.csv?$limit=1000000&$order=:id), pqi_county.csv)
  %get(%nrstr(https://health.data.ny.gov/resource/ivw2-k53g.csv?$limit=1000000&$order=:id&$where=discharge_year='2024'), facility.csv)
  /* 2.2 million stays: only the columns used, in pages of 250,000 */
  %do off=0 %to 2000000 %by 250000;
    %get(&soda/sf4k-39ay.csv?%nrstr($select)=&cols%nrstr(&$order)=:id%nrstr(&$limit)=250000%nrstr(&$offset)=&off, sparcs_&off..csv)
  %end;
  %get(https://www2.census.gov/programs-surveys/acs/summary_file/2024/table-based-SF/data/5YRData/acsdt5y2024-b01001.dat, acs_b01001.dat)
  %get(https://www2.census.gov/geo/docs/maps-data/data/rel2020/zcta520/tab20_zcta520_county20_natl.txt, zcta_county.txt)
  %get(https://www.nyc.gov/assets/doh/downloads/sas/episrv/chs2020_public.sas7bdat, chs2020_public.sas7bdat)
  %get(https://raw.githubusercontent.com/nychealth/EHDP-data/production/indicators/data/2151.json, ehdp_2151.json)
  %get(https://raw.githubusercontent.com/nychealth/EHDP-data/production/indicators/data/2132.json, ehdp_2132.json)
%mend;
%macro maybe_fetch; %if &fetch=1 %then %do; %fetch_all %end; %mend;
%maybe_fetch

/* --- Prevention Quality Indicators ------------------------------------ */
%macro read_pqi(file, ds, geo, len);
  data lib.&ds;
    infile raw("&file") dsd firstobs=2 truncover lrecl=1000;
    length year 8 version $8 &geo $&len pqi $8 pqi_name_src $90;
    input year :4. version $ &geo $ pqi $ pqi_name_src $ observed :best32. expected :best32.;
    label observed='Observed rate per 100,000' expected='Expected rate per 100,000';
  run;
%mend;
%read_pqi(pqi_zip.csv,    pqi_zip_raw,    zip,    10)
%read_pqi(pqi_county.csv, pqi_county_raw, county, 20)

/* --- State facility table, 2024 --------------------------------------- */
data lib.facility_2024;
  infile raw("facility.csv") dsd firstobs=2 truncover lrecl=2000;
  length hospital_name $112 fid_c $8 service $20 insurance $12 sex $8 dead $18 age $8 alos_c $8;
  input hospital_name $ fid_c $ service $ insurance $ sex $ dead $ age $
        discharge_year :4. discharges :comma32. alos_c $ rank :comma32.;
  facility_id=input(fid_c, best8.);
  alos=input(compress(alos_c,'+, '), best8.);   /* 904 cells read 120 + */
  if discharge_year=2024;
  drop fid_c alos_c rank;
run;

/* --- 2024 discharges --------------------------------------------------- */
%macro read_sparcs;
  %local off;
  %do off=0 %to 2000000 %by 250000;
    data work._p;
      infile raw("sparcs_&off..csv") dsd firstobs=2 truncover lrecl=2000;
      length hsa $20 hospital_county $15 fid_c $8 facility_name $112 age_group $11 zip3 $3
             gender $1 los_c $5 admit_type $15 drg $3 drg_name $90 severity $1 payer_src $26;
      input hsa $ hospital_county $ fid_c $ facility_name $ age_group $ zip3 $ gender $ los_c $
            admit_type $ drg $ drg_name $ severity $ payer_src $ total_charges :comma20. total_costs :comma20.;
      facility_id=input(fid_c, best8.);
      los_capped=(los_c='120 +' or index(los_c,'+')>0);
      los=input(compress(los_c,'+ '), best8.);
      drop fid_c los_c;
    run;
    proc append base=work.sparcs_all data=work._p; run;
  %end;
  data lib.sparcs_2024; set work.sparcs_all; run;
  proc datasets lib=work nolist; delete _p sparcs_all; quit;
%mend;
%read_sparcs

/* --- ACS 2020-2024 table B01001 (sex by age) --------------------------- */
data lib.acs_pop;
  infile raw("acs_b01001.dat") dlm='|' dsd firstobs=2 truncover lrecl=4000;
  length geo_id $30;
  array e{49} e1-e49; array m{49} m1-m49;
  input geo_id $ @;
  if not (geo_id=:'860Z200US' or geo_id=:'0500000US36' or geo_id='0400000US36') then delete;
  do i=1 to 49; input e{i} m{i} @; end;
  /* male lines 7-25 hold ages 18 and over; the female line is 24 further on */
  a18_29=0; a30_49=0; a50_69=0; a70=0; pop18_39=0;
  do i=7 to 25;
    n=e{i}+e{i+24};
    if      i<=11 then a18_29+n;
    else if i<=15 then a30_49+n;
    else if i<=21 then a50_69+n;
    else               a70+n;
    if i<=13 then pop18_39+n;
  end;
  pop18=sum(of a18_29 a30_49 a50_69 a70);
  pop40=pop18-pop18_39;
  keep geo_id a18_29 a30_49 a50_69 a70 pop18 pop18_39 pop40;
run;

/* --- ZIP Code Tabulation Area to county, largest land overlap ---------- */
data work.zc;
  infile raw("zcta_county.txt") dlm='|' dsd firstobs=2 truncover lrecl=2000;
  length zip $10 county $20 f1-f18 $60;
  input (f1-f18) ($);
  zip=f2; county_fips=f10; county=f11; land=input(f17, best20.);
  if county_fips=:'36' and zip ne ' ';
  county=tranwrd(tranwrd(county,' County',''),'St. Lawrence','St Lawrence');
  keep zip county land;
run;
proc sort data=work.zc; by zip descending land; run;
data lib.zcta_county; set work.zc; by zip; if first.zip; drop land; run;
