/*=============================================================================
  Program  : ds_mapping.sas
  Domain   : DS — Disposition
  Standard : CDISC SDTM IG v3.3 | Events class
  Study    : NEURO-001 | Author: Anna Ghazaryan
=============================================================================*/
%include "&root./macros/setup.sas";

data sdtm.ds;
  set rawdata.disposition;

  length STUDYID $20 DOMAIN $2 USUBJID $40
         DSTERM $200 DSDECOD $200 DSCAT $100 DSSCAT $100;

  STUDYID = 'NEURO-001';
  DOMAIN  = 'DS';
  USUBJID = catx('-', STUDYID, strip(SITEID), strip(SUBJID));

  DSTERM  = propcase(strip(DISP_TERM));

  /* DSDECOD — CDISC CT for disposition */
  select (upcase(strip(DISP_CODE)));
    when ('COMPLETED')            DSDECOD = 'COMPLETED';
    when ('WITHDREW CONSENT')     DSDECOD = 'WITHDRAWAL BY SUBJECT';
    when ('ADVERSE EVENT')        DSDECOD = 'ADVERSE EVENT';
    when ('LACK OF EFFICACY')     DSDECOD = 'LACK OF EFFICACY';
    when ('LOST TO FOLLOW-UP')    DSDECOD = 'LOST TO FOLLOW-UP';
    when ('PROTOCOL DEVIATION')   DSDECOD = 'PROTOCOL DEVIATION';
    when ('PHYSICIAN DECISION')   DSDECOD = 'PHYSICIAN DECISION';
    when ('DEATH')                DSDECOD = 'DEATH';
    otherwise                     DSDECOD = propcase(strip(DISP_CODE));
  end;

  DSCAT  = 'DISPOSITION EVENT';
  DSSCAT = propcase(strip(DISP_SUBCAT));

  if DISP_DATE ne . then DSDTC = put(DISP_DATE, yymmdd10.);

  /* Study epoch */
  EPOCH = propcase(strip(STUDY_EPOCH));

  keep STUDYID DOMAIN USUBJID DSSEQ DSTERM DSDECOD DSCAT DSSCAT DSDTC EPOCH;
run;

proc sort data=sdtm.ds; by USUBJID DSSEQ; run;
%put NOTE: ds_mapping.sas complete. N=%nobs(sdtm.ds);
