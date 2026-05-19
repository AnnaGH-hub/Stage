/*=============================================================================
  Program  : adeff.sas
  Dataset  : ADEFF — Efficacy Analysis Dataset (BDS structure)
  Standard : CDISC ADaM IG v1.3
  Study    : NEURO-001
  Author   : Anna Ghazaryan
  Created  : 2026-04-26
  Modified : 2026-05-22
  Inputs   : adam.adsl, adam.adae, sdtm.mi
  Output   : adam.adeff
  Parameters included:
    ARR     — Subject-level annualised relapse rate
    NRELPS  — Confirmed relapse count
    TARISK  — Time at risk (days)
    CDP12   — Confirmed disability progression at 12 weeks (Y/N)
    T1GDCNT — Gd+ T1 lesion count at each visit
    T2NEWCNT— New/enlarging T2 lesion count cumulative
    T2VOL   — T2 lesion volume
=============================================================================*/
%include "&root./macros/setup.sas";

/* ════════════════════════════════════════════════════════════════════════════
   PART A: ARR PARAMETERS
   ════════════════════════════════════════════════════════════════════════════ */

/* ── A1: Confirmed relapse count per subject ── */
proc sql;
  create table relapse_cnt as
  select a.USUBJID,
         sum(a.MSRELAPFL='Y' and a.IRCADJFL='Y') as NRELPS
                                         label='Number of Confirmed Relapses',
         s.TRTSDT,
         s.TRTEDT,
         s.TRTEDT - s.TRTSDT + 1         as TARISK
                                         label='Time at Risk (days)',
         s.TRT01PN,
         s.TRT01P,
         s.TRT01AN,
         s.TRT01A,
         s.SAFFL,
         s.ITTFL,
         s.BASEEDSC,
         s.PREDMT
  from adam.adae   a
  inner join adam.adsl s on a.USUBJID = s.USUBJID
  where s.ITTFL = 'Y' and a.TRTEMFL = 'Y'
  group by a.USUBJID, s.TRTSDT, s.TRTEDT, s.TRT01PN, s.TRT01P,
           s.TRT01AN, s.TRT01A, s.SAFFL, s.ITTFL, s.BASEEDSC, s.PREDMT;
quit;

/* ── A2: Subject-level ARR ── */
data arr_rows;
  set relapse_cnt;
  length PARAMCD $8 PARAM $200;

  /* ─ TARISK parameter ─ */
  PARAMCD = 'TARISK'; PARAM = 'Time at Risk (days)';
  AVAL = TARISK;
  output;

  /* ─ NRELPS parameter ─ */
  PARAMCD = 'NRELPS'; PARAM = 'Number of Confirmed Relapses';
  AVAL = NRELPS;
  output;

  /* ─ ARR parameter ─ */
  PARAMCD = 'ARR'; PARAM = 'Annualised Relapse Rate';
  if TARISK > 0 then AVAL = NRELPS / (TARISK / 365.25);
  else               AVAL = .;
  output;
run;

/* ════════════════════════════════════════════════════════════════════════════
   PART B: MRI PARAMETERS (from SDTM MI)
   ════════════════════════════════════════════════════════════════════════════ */

/* Get ADSL treatment variables */
proc sort data=adam.adsl(keep=USUBJID TRTSDT TRTEDT TRT01P TRT01A
                              TRT01PN TRT01AN SAFFL ITTFL BASEEDSC PREDMT)
          out=adsl_trt;
  by USUBJID;
run;

proc sort data=sdtm.mi; by USUBJID VISITNUM MITESTCD; run;

data mi_adsl;
  merge sdtm.mi  (in=inmi)
        adsl_trt (in=inadsl);
  by USUBJID;
  if inmi and inadsl;
run;

/* Baseline MRI values */
data mi_base;
  set mi_adsl(where=(MIBLFL='Y'));
  rename MISTRESN = BASE;
  keep USUBJID MITESTCD MISTRESN;
run;

/* All post-baseline MRI — merge baseline */
proc sort data=mi_base;    by USUBJID MITESTCD; run;
proc sort data=mi_adsl;    by USUBJID MITESTCD; run;

data mi_chg;
  merge mi_adsl (in=in1)
        mi_base (in=in2 rename=(BASE=_BASE));
  by USUBJID MITESTCD;
  if in1;

  /* Map MITESTCD to PARAMCD */
  select (MITESTCD);
    when ('MSGDCNT')  do; PARAMCD='T1GDCNT'; PARAM='Gd+ T1 Lesion Count'; end;
    when ('MSLT2CNT') do; PARAMCD='T2NEWCNT'; PARAM='New/Enlarging T2 Lesion Count'; end;
    when ('MSLT2VOL') do; PARAMCD='T2VOL';   PARAM='Total T2 Lesion Volume (cm3)'; end;
    otherwise         do; PARAMCD='';        PARAM=''; end;
  end;
  if PARAMCD = '' then delete;

  AVAL  = MISTRESN;
  BASE  = _BASE;
  if AVAL ne . and BASE ne . then do;
    CHG  = AVAL - BASE;
    PCHG = 100 * CHG / BASE;
  end;

  ABLFL = MIBLFL;

  keep USUBJID PARAMCD PARAM VISITNUM MIDTC MISTDY
       AVAL BASE CHG PCHG ABLFL
       TRT01P TRT01A TRT01PN TRT01AN SAFFL ITTFL BASEEDSC PREDMT;
run;

/* ════════════════════════════════════════════════════════════════════════════
   PART C: Stack all parameters
   ════════════════════════════════════════════════════════════════════════════ */
data adam.adeff;
  set arr_rows (in=inarr)
      mi_chg   (in=inmi);

  length PARAMCD $8 PARAM $200;

  /* Analysis flag: include in primary analysis */
  ANL01FL = 'Y';

  label
    PARAMCD  = 'Analysis Parameter Code'
    PARAM    = 'Analysis Parameter'
    AVAL     = 'Analysis Value'
    BASE     = 'Baseline Value'
    CHG      = 'Change from Baseline'
    PCHG     = 'Percent Change from Baseline'
    ABLFL    = 'Baseline Record Flag'
    ANL01FL  = 'Analysis Flag 01'
    TRT01P   = 'Planned Treatment'
    TRT01PN  = 'Planned Treatment (N)'
    SAFFL    = 'Safety Population Flag'
    ITTFL    = 'Intent-to-Treat Flag'
  ;
run;

proc sort data=adam.adeff; by USUBJID PARAMCD VISITNUM; run;

/* ════════════════════════════════════════════════════════════════════════════
   QC
   ════════════════════════════════════════════════════════════════════════════ */
proc freq data=adam.adeff;
  tables PARAMCD ANL01FL / missing;
  title 'ADEFF — QC: Parameter and flag distributions';
run;

proc means data=adam.adeff(where=(ITTFL='Y' and PARAMCD='ARR'))
           n nmiss mean std min max;
  var AVAL;
  class TRT01P;
  title 'ADEFF — QC: ARR by treatment arm (ITT)';
run;

proc means data=adam.adeff(where=(SAFFL='Y' and PARAMCD='T1GDCNT' and VISITNUM=48))
           n nmiss mean std min max median;
  var AVAL;
  class TRT01P;
  title 'ADEFF — QC: Gd+ T1 lesion count at Week 96 (Safety)';
run;

%put NOTE: adeff.sas complete. ADEFF obs=%nobs(adam.adeff);
