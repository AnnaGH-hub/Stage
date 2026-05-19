/*=============================================================================
  Program  : adsl.sas
  Dataset  : ADSL — Subject-Level Analysis Dataset
  Standard : CDISC ADaM IG v1.3 | Special Purpose
  Study    : NEURO-001
  Author   : Anna Ghazaryan
  Created  : 2026-04-22
  Modified : 2026-05-20
  Inputs   : sdtm.dm, sdtm.ds, sdtm.ex, sdtm.qs (EDSS baseline),
             sdtm.mh (prior relapse count), sdtm.cm (prior DMT)
  Output   : adam.adsl
  Notes    : One record per subject. All other ADaM datasets merge to ADSL.
             Population flags: ITTFL SAFFL PPROTFL COMPLFL RELPOPFL.
             MS-specific baseline vars: BASEEDSS BASEEDSC PREDMT NRELYR1.
=============================================================================*/
%include "&root./macros/setup.sas";
%include "&root./macros/m_denom.sas";

/* ════════════════════════════════════════════════════════════════════════════
   STEP 1: Base demographics from SDTM DM
   ════════════════════════════════════════════════════════════════════════════ */
data adsl_base;
  set sdtm.dm;

  length TRT01P $200 TRT01A $200 TRT01PN 8 TRT01AN 8;

  /* Planned and actual treatment */
  TRT01P = ARM;
  TRT01A = ACTARM;

  /* Numeric treatment codes (for modelling and sorting) */
  select (ARMCD);
    when ('NMX200')  TRT01PN = 1;   /* NeuroMod-X 200mg */
    when ('NMX400')  TRT01PN = 2;   /* NeuroMod-X 400mg */
    when ('PBO')     TRT01PN = 3;   /* Placebo           */
    when ('SCRNFAIL')TRT01PN = .;   /* Screen failure    */
    otherwise        TRT01PN = .;
  end;
  TRT01AN = TRT01PN;

  /* Screen failure flag */
  SCRFL = ifc(ARMCD = 'SCRNFAIL', 'Y', 'N');
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 2: First and last dose dates from EX
   ════════════════════════════════════════════════════════════════════════════ */
proc sql;
  create table ex_summary as
  select USUBJID,
         min(input(EXSTDTC, yymmdd10.)) as TRTSDT format=yymmdd10. label='Date of First Exposure',
         max(input(EXENDTC, yymmdd10.)) as TRTEDT format=yymmdd10. label='Date of Last Exposure'
  from sdtm.ex
  group by USUBJID;
quit;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 3: Disposition — completion and protocol deviations
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=sdtm.ds(where=(DSCAT='DISPOSITION EVENT'))
          out=ds_disp;
  by USUBJID;
run;

data ds_disp_last;
  set ds_disp;
  by USUBJID;
  if last.USUBJID;   /* take last disposition record */
  keep USUBJID DSDECOD;
run;

/* Protocol deviation flag (from PD dataset if available) */
%if %exist(rawdata.protocol_deviations) %then %do;
  proc sort data=rawdata.protocol_deviations(where=(PDCAT='MAJOR'))
            out=major_pd nodupkey;
    by USUBJID;
  run;
%end;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 4: Baseline EDSS from QS
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=sdtm.qs(where=(QSTESTCD='EDSS' and QSBLFL='Y'))
          out=qs_baseline;
  by USUBJID;
run;

data qs_bl;
  set qs_baseline;
  by USUBJID;
  if first.USUBJID;
  BASEEDSS = QSSTRESN;
  keep USUBJID BASEEDSS;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 5: Prior DMT flag from CM
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=sdtm.cm(where=(CMCAT='PRIOR DISEASE MODIFYING THERAPY'))
          out=prior_dmt nodupkey;
  by USUBJID;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 6: Relapses in prior 12 months from MH
   ════════════════════════════════════════════════════════════════════════════ */
proc sql;
  create table relapse_yr1 as
  select USUBJID,
         sum(NRELYR1_CONTRIB) as NRELYR1 label='Relapses in Prior 12 Months'
  from sdtm.mh
  group by USUBJID;
quit;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 7: Merge all sources
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=adsl_base;     by USUBJID; run;
proc sort data=ex_summary;    by USUBJID; run;
proc sort data=ds_disp_last;  by USUBJID; run;
proc sort data=qs_bl;         by USUBJID; run;
proc sort data=prior_dmt;     by USUBJID; run;
proc sort data=relapse_yr1;   by USUBJID; run;

data adsl_merged;
  merge adsl_base    (in=in1)
        ex_summary   (in=in2)
        ds_disp_last (in=in3)
        qs_bl        (in=in4)
        prior_dmt    (in=in5  keep=USUBJID)
        relapse_yr1  (in=in6)
        %if %exist(work.major_pd) %then major_pd (in=in7 keep=USUBJID);;
  by USUBJID;
  if in1;

  /* Treatment duration */
  if TRTSDT ne . and TRTEDT ne . then
    TRTDUR = TRTEDT - TRTSDT + 1;

  /* Prior DMT flag */
  PREDMT = ifc(in5, 'Y', 'N');

  /* ── Population flags ────────────────────────────────────────────── */

  /* ITT: all randomised subjects (not screen failures) */
  ITTFL = ifc(SCRFL ne 'Y', 'Y', 'N');

  /* Safety: ITT and received at least one dose */
  SAFFL = ifc(ITTFL = 'Y' and TRTSDT ne ., 'Y', 'N');

  /* Per-Protocol: safety subjects with no major protocol deviation */
  %if %exist(work.major_pd) %then
    PPROTFL = ifc(SAFFL = 'Y' and not in7, 'Y', 'N');
  %else
    PPROTFL = ifc(SAFFL = 'Y', 'Y', 'N');;

  /* Completers: completed full 96-week treatment period */
  COMPLFL = ifc(SAFFL = 'Y' and
                upcase(strip(DSDECOD)) = 'COMPLETED', 'Y', 'N');

  /* Relapse-evaluable: SAFFL + valid baseline EDSS */
  RELPOPFL = ifc(SAFFL = 'Y' and BASEEDSS ne ., 'Y', 'N');

  /* ── Baseline EDSS category ─────────────────────────────────────── */
  if      BASEEDSS < 4.0  then BASEEDSC = '<4.0';
  else if BASEEDSS <= 5.5 then BASEEDSC = '4.0-5.5';
  else if BASEEDSS >  5.5 then BASEEDSC = '>5.5';  /* protocol deviation */

  /* ── Variable labels ─────────────────────────────────────────────── */
  label
    USUBJID   = 'Unique Subject Identifier'
    AGE       = 'Age (years)'
    SEX       = 'Sex'
    RACE      = 'Race'
    ETHNIC    = 'Ethnicity'
    COUNTRY   = 'Country'
    TRT01P    = 'Planned Treatment for Period 01'
    TRT01A    = 'Actual Treatment for Period 01'
    TRT01PN   = 'Planned Treatment for Period 01 (N)'
    TRT01AN   = 'Actual Treatment for Period 01 (N)'
    TRTSDT    = 'Date of First Exposure to Treatment'
    TRTEDT    = 'Date of Last Exposure to Treatment'
    TRTDUR    = 'Total Treatment Duration (days)'
    SAFFL     = 'Safety Population Flag'
    ITTFL     = 'Intent-to-Treat Population Flag'
    PPROTFL   = 'Per-Protocol Population Flag'
    COMPLFL   = 'Completers Population Flag'
    RELPOPFL  = 'Relapse-Evaluable Population Flag'
    BASEEDSS  = 'Baseline EDSS Score'
    BASEEDSC  = 'Baseline EDSS Category'
    PREDMT    = 'Prior Disease-Modifying Therapy (Y/N)'
    NRELYR1   = 'Number of Relapses in Prior 12 Months'
  ;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 8: Final dataset
   ════════════════════════════════════════════════════════════════════════════ */
data adam.adsl;
  set adsl_merged;
  drop SCRFL;
run;

proc sort data=adam.adsl; by USUBJID; run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 9: QC
   ════════════════════════════════════════════════════════════════════════════ */
%chk_req_vars(ds=adam.adsl,
  varlist=USUBJID SUBJID SITEID AGE SEX TRT01P TRT01A TRT01PN TRT01AN
          TRTSDT TRTEDT TRTDUR SAFFL ITTFL PPROTFL COMPLFL RELPOPFL
          BASEEDSS BASEEDSC PREDMT NRELYR1);

proc freq data=adam.adsl;
  tables SAFFL ITTFL PPROTFL COMPLFL RELPOPFL TRT01P BASEEDSC PREDMT / missing;
  title 'ADSL — QC: Population flags and baseline stratification factors';
run;

proc means data=adam.adsl(where=(SAFFL='Y')) n nmiss mean std min max;
  var AGE BASEEDSS NRELYR1 TRTDUR;
  title 'ADSL — QC: Continuous baseline variables (Safety Population)';
run;

/* Population counts summary */
proc sql;
  title 'ADSL — Population Counts by Treatment Arm';
  select TRT01P,
         sum(ITTFL  ='Y') as ITT_N,
         sum(SAFFL  ='Y') as SAF_N,
         sum(PPROTFL='Y') as PP_N,
         sum(COMPLFL='Y') as COMP_N
  from adam.adsl
  group by TRT01P;
quit;

%put NOTE: adsl.sas complete. ADSL N=%nobs(adam.adsl);
%put NOTE: Safety N=%nobs(adam.adsl(where=(SAFFL='Y')));
%put NOTE: ITT    N=%nobs(adam.adsl(where=(ITTFL='Y')));
