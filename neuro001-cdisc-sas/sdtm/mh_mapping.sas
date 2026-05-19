/*=============================================================================
  Program  : mh_mapping.sas
  Domain   : MH — Medical History
  Standard : CDISC SDTM IG v3.3 | Events class
  Study    : NEURO-001
  Author   : Anna Ghazaryan | NEURO-001
=============================================================================*/
%include "&root./macros/setup.sas";

data sdtm.mh;
  set rawdata.medical_history;

  length STUDYID $20 DOMAIN $2 USUBJID $40
         MHTERM $200 MHDECOD $200 MHBODSYS $200
         MHCAT $50   MHONGO $1;

  STUDYID = 'NEURO-001';
  DOMAIN  = 'MH';
  USUBJID = catx('-', STUDYID, strip(SITEID), strip(SUBJID));

  /* MedDRA coding */
  MHTERM   = propcase(strip(MH_VERBATIM));
  MHDECOD  = propcase(strip(MH_PT));
  MHBODSYS = propcase(strip(MH_SOC));

  /* Category: prior MS relapses flagged separately */
  if upcase(strip(MH_CAT)) = 'MS RELAPSE HISTORY'
    then MHCAT = 'MS RELAPSE HISTORY';
  else MHCAT = propcase(strip(MH_CAT));

  /* Prior DMT history category — captured in SUPPMH */
  PRIOR_DMT_FLAG = ifc(upcase(strip(MH_CAT)) = 'PRIOR DISEASE MODIFYING THERAPY', 'Y', '');

  /* Number of relapses in the prior 12 months (for ADSL derivation) */
  if MHCAT = 'MS RELAPSE HISTORY'
    and input(MHSTDTC, yymmdd10.) >= (RFSTDT - 365.25)
    then NRELYR1_CONTRIB = 1;
  else NRELYR1_CONTRIB = 0;

  /* Dates */
  if MH_START ne . then MHSTDTC = put(MH_START, yymmdd10.);
  if MH_END   ne . then MHENDTC = put(MH_END,   yymmdd10.);
  MHONGO = ifc(MH_END = ., 'Y', '');

  keep STUDYID DOMAIN USUBJID MHSEQ MHTERM MHDECOD MHBODSYS MHCAT
       MHSTDTC MHENDTC MHONGO PRIOR_DMT_FLAG NRELYR1_CONTRIB;
run;

proc sort data=sdtm.mh; by USUBJID MHSEQ; run;

%put NOTE: mh_mapping.sas complete. N=%nobs(sdtm.mh);
