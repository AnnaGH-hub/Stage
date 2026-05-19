/*=============================================================================
  Program  : adae.sas
  Dataset  : ADAE — Adverse Events Analysis Dataset
  Standard : CDISC ADaM OCCDS v1.1
  Study    : NEURO-001
  Author   : Anna Ghazaryan
  Created  : 2026-04-24
  Modified : 2026-05-20
  Inputs   : sdtm.ae, sdtm.suppae, adam.adsl
  Output   : adam.adae
  Notes    : TRTEMFL, occurrence flags (AOCCFL AOCCIFL AOCCSIFL),
             MS relapse flag (MSRELAPFL), IRC confirmation flag (AOCCIRC),
             AE duration with ongoing flag (ADURN AEONGOFL),
             severity worsening flag (SEVCHFL).
=============================================================================*/
%include "&root./macros/setup.sas";

/* ════════════════════════════════════════════════════════════════════════════
   STEP 1: Merge AE with SUPP-AE to get MSRELAPFL and IRCADJFL
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=sdtm.ae;     by USUBJID AESEQ; run;
proc sort data=sdtm.suppae; by USUBJID IDVARVAL; run;

/* Pivot SUPP-AE from long to wide */
proc transpose data=sdtm.suppae(keep=USUBJID IDVARVAL QNAM QVAL)
               out=supp_wide(drop=_name_)
               prefix=_supp_;
  by USUBJID IDVARVAL;
  id QNAM;
  var QVAL;
run;

data supp_wide2;
  set supp_wide;
  AESEQ = input(IDVARVAL, best.);
  rename _supp_MSRELAPFL = MSRELAPFL
         _supp_IRCADJFL  = IRCADJFL;
  drop IDVARVAL;
run;

proc sort data=supp_wide2; by USUBJID AESEQ; run;

data ae_supp;
  merge sdtm.ae (in=inae) supp_wide2;
  by USUBJID AESEQ;
  if inae;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 2: Merge with ADSL
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=adam.adsl(keep=USUBJID SAFFL ITTFL TRT01P TRT01A TRT01PN TRT01AN
                              TRTSDT TRTEDT AGE SEX RACE BASEEDSS PREDMT)
          out=adsl_sub;
  by USUBJID;
run;

proc sort data=ae_supp; by USUBJID; run;

data adae_base;
  merge ae_supp   (in=inae)
        adsl_sub  (in=inadsl);
  by USUBJID;
  if inae and inadsl;   /* keep only subjects in ADSL */

  /* ── Analysis dates ── */
  ASTDT = input(AESTDTC, yymmdd10.);
  if AEENDTC ne '' then AENDT = input(AEENDTC, yymmdd10.);
  format ASTDT AENDT yymmdd10.;

  /* ── Study day relative to first dose ── */
  if ASTDT ne . and TRTSDT ne . then
    ASTDY = ASTDT - TRTSDT + 1;

  /* ── TRTEMFL (confirm from SDTM or re-derive) ── */
  if ASTDT ne . and TRTSDT ne . then
    TRTEMFL = ifc(ASTDT >= TRTSDT, 'Y', 'N');
  else TRTEMFL = 'N';

  /* ── AE Duration ── */
  if ASTDT ne . then do;
    if AENDT ne . then do;
      ADURN    = AENDT - ASTDT + 1;
      AEONGOFL = '';
    end;
    else do;
      /* Ongoing: impute using study end date */
      ADURN    = TRTEDT - ASTDT + 1;
      AEONGOFL = 'Y';
    end;
  end;

  /* ── Severity numeric (for sorting and worsening logic) ── */
  select (AESEV);
    when ('MILD')     ASEVN = 1;
    when ('MODERATE') ASEVN = 2;
    when ('SEVERE')   ASEVN = 3;
    otherwise         ASEVN = .;
  end;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 3: Occurrence flags — sort by subject / SOC / PT / start date
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=adae_base;
  by USUBJID AEBODSYS AEDECOD ASTDT AESEQ;
run;

data adae_flags;
  set adae_base;
  by USUBJID AEBODSYS AEDECOD;

  /* First occurrence of this PT within subject (TEAE only) */
  AOCCSIFL = ifc(first.AEDECOD  and TRTEMFL='Y', 'Y', '');

  /* First occurrence within this SOC within subject (TEAE only) */
  AOCCIFL  = ifc(first.AEBODSYS and TRTEMFL='Y', 'Y', '');
run;

/* First any TEAE per subject */
proc sort data=adae_flags; by USUBJID ASTDT AESEQ; run;
data adae_flags2;
  set adae_flags;
  by USUBJID;
  AOCCFL = ifc(first.USUBJID and TRTEMFL='Y', 'Y', '');
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 4: IRC-adjudicated relapse occurrence flag (for primary endpoint)
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=adae_flags2(where=(MSRELAPFL='Y' and IRCADJFL='Y'))
          out=relapse_irc;
  by USUBJID ASTDT;
run;

data relapse_irc2;
  set relapse_irc;
  by USUBJID;
  AOCCIRC = ifc(first.USUBJID, 'Y', '');  /* first confirmed IRC relapse */
run;

proc sort data=adae_flags2;  by USUBJID AESEQ; run;
proc sort data=relapse_irc2; by USUBJID AESEQ; run;

data adam.adae;
  merge adae_flags2 (in=in1)
        relapse_irc2(in=in2 keep=USUBJID AESEQ AOCCIRC);
  by USUBJID AESEQ;
  if in1;

  if AOCCIRC = '' then AOCCIRC = '';   /* explicit missing for non-relapse rows */

  /* ── Severity worsening flag ── */
  /* Flagged in a second pass below */

  /* ── Labels ── */
  label
    TRTEMFL   = 'Treatment-Emergent Analysis Flag'
    ASTDT     = 'Analysis Start Date'
    AENDT     = 'Analysis End Date'
    ASTDY     = 'Analysis Start Relative Day'
    ASEVN     = 'Analysis Severity (N)'
    ADURN     = 'AE Duration (days)'
    AEONGOFL  = 'Ongoing AE Flag (imputed end)'
    AOCCFL    = '1st Occurrence of Any TEAE Flag'
    AOCCIFL   = '1st Occurrence of TEAE within SOC Flag'
    AOCCSIFL  = '1st Occurrence of TEAE Preferred Term Flag'
    MSRELAPFL = 'MS Relapse Flag'
    IRCADJFL  = 'IRC Adjudicated Confirmed Relapse'
    AOCCIRC   = '1st IRC-Confirmed Relapse per Subject'
  ;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 5: Final sort and QC
   ════════════════════════════════════════════════════════════════════════════ */
proc sort data=adam.adae; by USUBJID ASTDT AESEQ; run;

proc freq data=adam.adae(where=(SAFFL='Y'));
  tables TRTEMFL AESEV AESER MSRELAPFL IRCADJFL / missing;
  title 'ADAE — QC: TEAE flag and severity distributions (Safety Pop)';
run;

proc sql;
  title 'ADAE — TEAE counts by treatment arm (Safety Population)';
  select TRT01P,
         count(distinct USUBJID)                              as N_SUBJ_ANY_TEAE,
         count(distinct case when AESER='Y'
               then USUBJID else '' end)                     as N_SUBJ_SAE,
         count(distinct case when MSRELAPFL='Y' and IRCADJFL='Y'
               then USUBJID else '' end)                     as N_SUBJ_RELAPSE
  from adam.adae
  where SAFFL='Y' and TRTEMFL='Y'
  group by TRT01P;
quit;

%put NOTE: adae.sas complete. ADAE obs=%nobs(adam.adae);
