/*=============================================================================
  Program  : ex_mapping.sas
  Domain   : EX — Exposure
  Standard : CDISC SDTM IG v3.3 | Interventions class
  Study    : NEURO-001 | Author: Anna Ghazaryan
=============================================================================*/
%include "&root./macros/setup.sas";

data sdtm.ex;
  set rawdata.drug_exposure;

  length STUDYID $20 DOMAIN $2 USUBJID $40
         EXTRT $200 EXDOSE 8 EXDOSU $20
         EXDOSFRM $50 EXROUTE $100 EXDOSFRQ $50
         EXSTDTC $20 EXENDTC $20;

  STUDYID  = 'NEURO-001';
  DOMAIN   = 'EX';
  USUBJID  = catx('-', STUDYID, strip(SITEID), strip(SUBJID));

  /* Study treatment name matches randomised arm */
  EXTRT    = propcase(strip(DRUG_NAME));
  EXDOSE   = DOSE_VALUE;
  EXDOSU   = upcase(strip(DOSE_UNIT));
  EXDOSFRM = propcase(strip(DOSE_FORM));
  EXROUTE  = 'ORAL';
  EXDOSFRQ = 'QD';   /* Once daily — per protocol */

  if EX_START ne . then EXSTDTC = put(EX_START, yymmdd10.);
  if EX_END   ne . then EXENDTC = put(EX_END,   yymmdd10.);

  /* Study day */
  if EX_START ne . and RFSTDT ne . then
    EXSTDY = EX_START - RFSTDT + 1;

  keep STUDYID DOMAIN USUBJID EXSEQ EXTRT EXDOSE EXDOSU
       EXDOSFRM EXROUTE EXDOSFRQ EXSTDTC EXENDTC EXSTDY;
run;

proc sort data=sdtm.ex; by USUBJID EXSTDTC; run;
%put NOTE: ex_mapping.sas complete. N=%nobs(sdtm.ex);
