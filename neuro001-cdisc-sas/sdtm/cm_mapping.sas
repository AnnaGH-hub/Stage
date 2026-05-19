/*=============================================================================
  Program  : cm_mapping.sas
  Domain   : CM — Concomitant Medications
  Standard : CDISC SDTM IG v3.3 | Interventions class
  Study    : NEURO-001
  Author   : Anna Ghazaryan | NEURO-001
  Notes    : WHO Drug coded at ATC level. Prior DMTs flagged in CMCAT.
             Corticosteroid use (relapse treatment) linked to AE via date window.
=============================================================================*/
%include "&root./macros/setup.sas";

data sdtm.cm;
  set rawdata.conmed;

  length STUDYID $20 DOMAIN $2 USUBJID $40
         CMTRT $200 CMDECOD $200 CMCAT $100
         CMINDC $200 CMROUTE $100 CMDOSFRM $50
         CMSTDTC $20 CMENDTC $20;

  STUDYID = 'NEURO-001';
  DOMAIN  = 'CM';
  USUBJID = catx('-', STUDYID, strip(SITEID), strip(SUBJID));

  CMTRT   = propcase(strip(DRUG_NAME));
  CMDECOD = propcase(strip(WHO_PREFERRED));   /* WHO Drug preferred name */
  CMATC   = upcase(strip(ATC_CODE));          /* ATC code                */
  CMINDC  = propcase(strip(INDICATION));
  CMROUTE = propcase(strip(ROUTE));
  CMDOSFRM= propcase(strip(DOSE_FORM));
  CMDOSE  = DOSE_VALUE;
  CMDOSU  = upcase(strip(DOSE_UNIT));
  CMDOSFRQ= propcase(strip(DOSE_FREQ));

  /* Category */
  select (upcase(strip(MED_CATEGORY)));
    when ('PRIOR DMT')
      CMCAT = 'PRIOR DISEASE MODIFYING THERAPY';
    when ('RELAPSE TREATMENT','CORTICOSTEROID')
      CMCAT = 'RELAPSE TREATMENT';
    when ('SYMPTOMATIC')
      CMCAT = 'SYMPTOMATIC MS TREATMENT';
    otherwise
      CMCAT = 'GENERAL CONCOMITANT MEDICATION';
  end;

  /* Dates */
  if CM_START ne . then CMSTDTC = put(CM_START, yymmdd10.);
  if CM_END   ne . then CMENDTC = put(CM_END,   yymmdd10.);
  CMONGO = ifc(CM_END = ., 'Y', '');

  keep STUDYID DOMAIN USUBJID CMSEQ CMTRT CMDECOD CMATC CMINDC
       CMCAT CMROUTE CMDOSFRM CMDOSE CMDOSU CMDOSFRQ
       CMSTDTC CMENDTC CMONGO;
run;

proc sort data=sdtm.cm; by USUBJID CMSEQ; run;
%put NOTE: cm_mapping.sas complete. N=%nobs(sdtm.cm);
