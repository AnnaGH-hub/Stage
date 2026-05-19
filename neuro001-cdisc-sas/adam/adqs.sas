/*=============================================================================
  Program  : adqs.sas
  Dataset  : ADQS — Questionnaire/Scale Analysis Dataset (BDS structure)
  Standard : CDISC ADaM IG v1.3
  Study    : NEURO-001
  Author   : Anna Ghazaryan
  Created  : 2026-04-28
  Modified : 2026-05-22
  Inputs   : sdtm.qs, adam.adsl
  Output   : adam.adqs
  Notes    : One record per subject per visit for EDSS and each FSS.
             CDW derivation: two-pass algorithm with RETAIN-based
             first-event-only rule. EDSS threshold: >=1.0 pt if BASEEDSS<5.5,
             >=0.5 pt if BASEEDSS>=5.5 (per SAP).
=============================================================================*/
%include "&root./macros/setup.sas";

/* ════════════════════════════════════════════════════════════════════════════
   STEP 1: Merge QS with ADSL
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=sdtm.qs;  by USUBJID; run;
proc sort data=adam.adsl(keep=USUBJID TRTSDT TRTEDT TRT01P TRT01A TRT01PN TRT01AN
                              SAFFL ITTFL RELPOPFL BASEEDSS BASEEDSC PREDMT)
          out=adsl_sub;
  by USUBJID;
run;

data adqs_base;
  merge sdtm.qs  (in=inqs)
        adsl_sub (in=inadsl);
  by USUBJID;
  if inqs and inadsl;

  length PARAMCD $8 PARAM $200;

  /* Map QSTESTCD to ADaM PARAMCD */
  select (QSTESTCD);
    when ('EDSS')   do; PARAMCD='EDSS';  PARAM='Expanded Disability Status Scale'; end;
    when ('EDSSPY') do; PARAMCD='EDSSPY';PARAM='EDSS Pyramidal Function Score'; end;
    when ('EDSSCY') do; PARAMCD='EDSSCY';PARAM='EDSS Cerebellar Function Score'; end;
    when ('EDSSBS') do; PARAMCD='EDSSBS';PARAM='EDSS Brainstem Function Score'; end;
    when ('EDSSSY') do; PARAMCD='EDSSSY';PARAM='EDSS Sensory Function Score'; end;
    when ('EDSSBB') do; PARAMCD='EDSSBB';PARAM='EDSS Bowel and Bladder Function Score'; end;
    when ('EDSSVI') do; PARAMCD='EDSSVI';PARAM='EDSS Visual Function Score'; end;
    when ('EDSSCB') do; PARAMCD='EDSSCB';PARAM='EDSS Cerebral Function Score'; end;
    when ('EDSSOT') do; PARAMCD='EDSSOT';PARAM='EDSS Other Function Score'; end;
    otherwise       do; PARAMCD='';      PARAM=''; end;
  end;
  if PARAMCD = '' then delete;

  AVAL  = QSSTRESN;
  ABLFL = QSBLFL;
  ADT   = input(QSDTC, yymmdd10.);
  format ADT yymmdd10.;

  if ADT ne . and TRTSDT ne . then
    ADY = ADT - TRTSDT + 1;

  /* Analysis flag: use VISITNUM 1–48 (protocol visits only) */
  ANL01FL = ifc(VISITNUM in (1,4,8,12,24,36,48), 'Y', '');
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 2: Merge baseline EDSS for BASE and CHG
   ════════════════════════════════════════════════════════════════════════════ */
data qs_bl;
  set adqs_base(where=(ABLFL='Y' and PARAMCD='EDSS'));
  rename AVAL = BASE_EDSS;
  keep USUBJID BASE_EDSS;
run;

proc sort data=qs_bl    nodupkey; by USUBJID; run;
proc sort data=adqs_base; by USUBJID PARAMCD VISITNUM; run;

data adqs_chg;
  merge adqs_base (in=in1)
        qs_bl     (in=in2);
  by USUBJID;
  if in1;

  BASE = BASE_EDSS;
  if PARAMCD = 'EDSS' and AVAL ne . and BASE ne . then do;
    CHG  = AVAL - BASE;
    PCHG = 100 * (AVAL - BASE) / BASE;
  end;
  drop BASE_EDSS;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 3: CDW derivation — two-pass algorithm
   Pass 1: Flag candidate worsening visits (CHG >= threshold)
   Pass 2: Confirm sustained at next qualifying visit (>=12 weeks later)
   Rule:   First confirmed CDW only (RETAIN-based, clock not restarted)
   ════════════════════════════════════════════════════════════════════════════ */

/* -- 3a: work only with EDSS parameter, post-baseline, protocol visits -- */
data edss_pb;
  set adqs_chg;
  where PARAMCD='EDSS' and ANL01FL='Y' and RELPOPFL='Y' and VISITNUM > 1;

  /* CDW threshold (SAP-specified) */
  if BASE < 5.5 then _thresh = 1.0;
  else               _thresh = 0.5;

  /* Candidate worsening */
  CDWCAND = ifc(CHG >= _thresh, 'Y', 'N');
run;

proc sort data=edss_pb; by USUBJID VISITNUM ADT; run;

/* -- 3b: look-ahead self-join to check confirmation at next visit --------- */
proc sql;
  create table cdw_confirm as
  select a.USUBJID,
         a.VISITNUM         as CANDVISIT,
         a.ADT              as CANDDT,
         a.CDWCAND,
         a.CHG              as CANDCHG,
         b.VISITNUM         as CONFVISIT,
         b.ADT              as CONFDT,
         b.CHG              as CONFCHG,
         b._thresh          as _THRESH,
         /* Confirmation criteria: next visit >= 12 weeks (84 days) later
            AND EDSS still >= threshold above baseline                      */
         ifc(b.ADT - a.ADT >= 84
             and b.CHG >= b._thresh, 'Y', 'N') as CDW12FL
  from edss_pb a
  left join edss_pb b
    on  a.USUBJID  = b.USUBJID
    and b.VISITNUM = (select min(c.VISITNUM) from edss_pb c
                      where c.USUBJID = a.USUBJID
                        and c.VISITNUM > a.VISITNUM)
  where a.CDWCAND = 'Y';
quit;

/* -- 3c: first CDW event only per subject ---------------------------------- */
proc sort data=cdw_confirm(where=(CDW12FL='Y')) out=cdw_first;
  by USUBJID CANDDT;
run;

data cdw_first2;
  set cdw_first;
  by USUBJID;
  if first.USUBJID;   /* first confirmed CDW event only */
  CDWDT    = CANDDT;
  CDWVISIT = CANDVISIT;
  format CDWDT yymmdd10.;
  keep USUBJID CDWDT CDWVISIT CDW12FL;
run;

/* -- 3d: Merge CDW flags back to ADQS ------------------------------------- */
proc sort data=adqs_chg;  by USUBJID; run;
proc sort data=cdw_first2; by USUBJID; run;

data adam.adqs;
  merge adqs_chg  (in=in1)
        cdw_first2(in=in2);
  by USUBJID;
  if in1;

  /* CDW flag: mark the visit where CDW first confirmed */
  if PARAMCD='EDSS' and VISITNUM=CDWVISIT then CDWFL='Y';
  else CDWFL='';

  label
    PARAMCD = 'Analysis Parameter Code'
    PARAM   = 'Analysis Parameter'
    AVAL    = 'Analysis Value (EDSS/FSS Score)'
    BASE    = 'Baseline EDSS Score'
    CHG     = 'Change from Baseline'
    PCHG    = 'Percent Change from Baseline'
    ABLFL   = 'Analysis Baseline Flag'
    ANL01FL = 'Analysis Flag 01 (Protocol Visits)'
    CDWFL   = 'Confirmed Disability Worsening Flag (12-week)'
    CDWDT   = 'Date of First Confirmed CDW'
  ;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 4: Final sort and QC
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=adam.adqs; by USUBJID PARAMCD VISITNUM; run;

proc freq data=adam.adqs(where=(RELPOPFL='Y' and PARAMCD='EDSS'));
  tables VISITNUM ANL01FL CDWFL / missing;
  title 'ADQS — QC: EDSS visit and CDW flag distributions (Relapse-Evaluable Pop)';
run;

proc means data=adam.adqs(where=(RELPOPFL='Y' and PARAMCD='EDSS' and ANL01FL='Y'))
           n nmiss mean std min max;
  var AVAL CHG;
  class TRT01P VISITNUM;
  title 'ADQS — QC: EDSS and change by treatment/visit';
run;

/* CDW summary */
proc sql;
  title 'ADQS — CDW summary by treatment arm (Relapse-Evaluable Population)';
  select TRT01P,
         count(distinct USUBJID)                              as N_TOT,
         count(distinct case when CDWFL='Y'
               then USUBJID else '' end)                     as N_CDW,
         calculated N_CDW / calculated N_TOT * 100           as PCT_CDW format=5.1
  from adam.adqs
  where RELPOPFL='Y' and PARAMCD='EDSS'
  group by TRT01P;
quit;

%put NOTE: adqs.sas complete. ADQS obs=%nobs(adam.adqs);
