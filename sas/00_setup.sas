/*---------------------------------------------------------------------------
  00_setup.sas   Folders, options, formats and shared macros
  Project: Preventable NY. Independent work on public data; not a product of
  any government agency.
---------------------------------------------------------------------------*/
%macro set_root;
  %global root;
  %if %superq(root)= %then %let root=%sysget(HOME)/ny-preventable-stays;
%mend;
%set_root

options dlcreatedir nofmterr validvarname=v7 msglevel=i compress=yes mergenoby=warn;
libname lib   "&root/data";
libname chs   "&root/raw";
filename raw  "&root/raw";
%global out mincell minrate ratio_year drgs;   /* global, so every step sees them */
%let out=&root/exports;
libname mk1 "&root/exports"; libname mk1 clear;
libname mk2 "&root/raw";     libname mk2 clear;

/* Reporting rules, stated once and used everywhere.
   MINCELL : counts of 1 to 10 are suppressed (CMS cell-size policy, which the
             SPARCS Mandatory Publication Guidelines, Aug 2025, tell users to follow)
   MINRATE : rates resting on fewer than 20 events are marked unreliable
             (NYSDOH "Rates Based on Small Numbers"; RSE is about 22% at 20)      */
%let mincell=10;
%let minrate=20;
%let ratio_year=2023;
%let drgs='139','140','141','194','199','420','463';

proc format;
  /* county of residence or hospital -> state Health Service Area */
  value $region
    'Bronx','Kings','New York','Queens','Richmond'                       ='New York City'
    'Nassau','Suffolk'                                                   ='Long Island'
    'Dutchess','Orange','Putnam','Rockland','Sullivan','Ulster',
    'Westchester'                                                        ='Hudson Valley'
    'Albany','Clinton','Columbia','Delaware','Essex','Franklin','Fulton',
    'Greene','Hamilton','Montgomery','Otsego','Rensselaer','Saratoga',
    'Schenectady','Schoharie','Warren','Washington'                      ='Capital/Adirondacks'
    'Cayuga','Cortland','Herkimer','Jefferson','Lewis','Madison','Oneida',
    'Onondaga','Oswego','St Lawrence','Tompkins'                         ='Central NY'
    'Chemung','Livingston','Monroe','Ontario','Schuyler','Seneca',
    'Steuben','Wayne','Yates'                                            ='Finger Lakes'
    'Broome','Chenango','Tioga'                                          ='Southern Tier'
    'Allegany','Cattaraugus','Chautauqua','Erie','Genesee','Niagara',
    'Orleans','Wyoming'                                                  ='Western NY'
    other                                                                ='Unassigned';
  value $borough
    'Bronx'='Bronx' 'Kings'='Brooklyn' 'New York'='Manhattan'
    'Queens'='Queens' 'Richmond'='Staten Island' other=' ';
  value $pqiname
    'PQI_01'='Diabetes, short-term complications'
    'PQI_03'='Diabetes, long-term complications'
    'PQI_05'='COPD or asthma, age 40+'
    'PQI_07'='Hypertension'
    'PQI_08'='Heart failure'
    'PQI_10'='Dehydration (retired 2018)'
    'PQI_11'='Bacterial pneumonia'
    'PQI_12'='Urinary tract infection'
    'PQI_13'='Angina without procedure (retired 2015)'
    'PQI_14'='Uncontrolled diabetes'
    'PQI_15'='Asthma, age 18-39'
    'PQI_16'='Lower-extremity amputation, diabetes'
    'PQI_90'='Overall composite'
    'PQI_91'='Acute composite'
    'PQI_92'='Chronic composite'
    'PQI_S01'='All diabetes composite'
    'PQI_S02'='All circulatory composite'
    'PQI_S03'='All respiratory composite';
  value $drggrp
    '139'='Pneumonia' '140'='COPD' '141'='Asthma' '194'='Heart failure'
    '199'='Hypertension' '420'='Diabetes' '463'='Kidney and urinary tract infection';
  value $payer
    'Medicare'='Medicare' 'Medicaid'='Medicaid'
    'Private Health Insurance','Blue Cross/Blue Shield',
    'Managed Care, Unspecified'='Commercial'
    'Self-Pay'='Self-pay' ' '='Unknown' other='Other';
  value fstatus
    1='Above the 99.8% limit' 2='Above the 95% limit' 3='Within the limits'
    4='Below the 95% limit'   5='Below the 99.8% limit' 9='Not tested';
run;

/* CSV export with a row count written to the log */
%macro to_csv(data, file);
  proc export data=&data outfile="&out/&file..csv" dbms=csv replace; run;
%mend;
