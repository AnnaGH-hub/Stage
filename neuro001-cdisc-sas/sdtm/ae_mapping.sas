/*=============================================================================
  Program  : ae_mapping.sas
  Domain   : AE — Adverse Events
  Standard : CDISC SDTM IG v3.3 | Events class
  Study    : NEURO-001
  Author   : Anna Ghazaryan
  Created  : 2026-04-12
  Modified : 2026-05-15
  Inputs   : rawdata.adverse_events, rawdata.relapse_adjudication,
             sdtm.dm (for RFSTDTC linkage)
  Output   : sdtm.ae, sdtm.suppa_ae (supplemental — MSRELAPFL, IRCADJFL)
  Notes    : MedDRA v26.0 coding. TRTEMFL derived from RFSTDTC.
             MS relapse AEs flagged via SUPP-AE for primary endpoint linkage.
=============================================================================*/
%include "&root./macros/setup.sas";

/* ── Step 1: Merge AE with DM to get first-dose date ───────────────────── */
proc sort data=sdtm.dm(keep=USUBJID RFSTDTC) out=dm_dates; by USUBJID; run;

data ae_work;
  merge rawdata.adverse_events (in=inae)
        dm_dates               (in=indm);
  by USUBJID;
  if inae;
  _rfst = input(RFSTDTC, yymmdd10.);
run;

/* ── Step 2: Merge with IRC relapse adjudication data ───────────────────── */
proc sort data=rawdata.relapse_adjudication out=irc_sort; by USUBJID AE_SEQ; run;

data ae_irc;
  merge ae_work  (in=inae)
        irc_sort (in=inirc keep=USUBJID AE_SEQ IRC_CONFIRMED);
  by USUBJID AE_SEQ;
  if inae;
run;

/* ── Step 3: Map to SDTM AE ─────────────────────────────────────────────── */
data sdtm.ae;
  set ae_irc;
  by USUBJID;

  length STUDYID $20  DOMAIN $2   USUBJID $40
         AETERM  $200 AEDECOD $200 AEBODSYS $200
         AEHLT   $200 AEHLGT  $200
         AESEV   $20  AESER   $1   AEREL    $200
         AEACN   $200 AEOUT   $200
         AESTDTC $20  AEENDTC $20  AESTDY   8
         TRTEMFL $1;

  STUDYID = 'NEURO-001';
  DOMAIN  = 'AE';

  /* ── Sequence number per subject ── */
  retain _seq 0 _prev '';
  if USUBJID ne _prev then _seq = 0;
  _seq + 1;
  AESEQ = _seq;
  _prev = USUBJID;

  /* ── AE terms (MedDRA v26.0) ── */
  AETERM   = propcase(strip(AE_VERBATIM));   /* verbatim                */
  AEDECOD  = propcase(strip(AE_PT));         /* Preferred Term          */
  AEHLT    = propcase(strip(AE_HLT));        /* High Level Term         */
  AEHLGT   = propcase(strip(AE_HLGT));       /* High Level Group Term   */
  AEBODSYS = propcase(strip(AE_SOC));        /* System Organ Class      */

  /* ── Severity (CTCAE grade → CDISC CT) ── */
  select (CTCAE_GRADE);
    when (1)     AESEV = 'MILD';
    when (2)     AESEV = 'MODERATE';
    when (3,4,5) AESEV = 'SEVERE';
    otherwise    AESEV = '';
  end;

  /* ── Serious flag ── */
  AESER = ifc(upcase(strip(SERIOUS_FLAG)) = 'Y', 'Y', 'N');

  /* ── Causality / relatedness ── */
  select (upcase(strip(RELATEDNESS)));
    when ('RELATED','POSSIBLY RELATED','PROBABLY RELATED')
      AEREL = 'RELATED';
    when ('NOT RELATED','UNLIKELY RELATED')
      AEREL = 'NOT RELATED';
    otherwise
      AEREL = 'UNKNOWN';
  end;

  /* ── Action taken ── */
  AEACN = propcase(strip(ACTION_TAKEN));

  /* ── Outcome ── */
  select (upcase(strip(OUTCOME)));
    when ('RECOVERED','RESOLVED')
      AEOUT = 'RECOVERED/RESOLVED';
    when ('RECOVERING','RESOLVING')
      AEOUT = 'RECOVERING/RESOLVING';
    when ('NOT RECOVERED','NOT RESOLVED','PERSISTING')
      AEOUT = 'NOT RECOVERED/NOT RESOLVED';
    when ('SEQUELAE')
      AEOUT = 'RECOVERED/RESOLVED WITH SEQUELAE';
    when ('FATAL','DEATH')
      AEOUT = 'FATAL';
    otherwise
      AEOUT = 'UNKNOWN';
  end;

  /* ── Dates (ISO 8601) ── */
  AESTDTC = put(AE_START, yymmdd10.);
  if AE_END ne . then AEENDTC = put(AE_END, yymmdd10.);

  /* ── Study day ── */
  if AE_START ne . and _rfst ne . then
    AESTDY = AE_START - _rfst + 1;

  /* ── Treatment-emergent flag ── */
  if AE_START ne . and _rfst ne . then
    TRTEMFL = ifc(AE_START >= _rfst, 'Y', 'N');

  keep STUDYID DOMAIN USUBJID AESEQ
       AETERM AEDECOD AEHLT AEHLGT AEBODSYS
       AESEV AESER AEREL AEACN AEOUT
       AESTDTC AEENDTC AESTDY TRTEMFL
       IRC_CONFIRMED;  /* used to build SUPP-AE */
run;

/* ── Step 4: Build SUPP-AE for MS relapse flags ─────────────────────────── */
data sdtm.suppae;
  set sdtm.ae;
  keep STUDYID RDOMAIN USUBJID IDVAR IDVARVAL QNAM QLABEL QVAL;

  RDOMAIN = 'AE';
  IDVAR   = 'AESEQ';
  IDVARVAL= put(AESEQ, best.);

  /* MS Relapse flag */
  QNAM   = 'MSRELAPFL';
  QLABEL = 'MS Relapse Flag';
  QVAL   = ifc(AEDECOD = 'Multiple Sclerosis Relapse', 'Y', 'N');
  output;

  /* IRC adjudicated confirmation flag */
  QNAM   = 'IRCADJFL';
  QLABEL = 'IRC Adjudicated Confirmed Relapse';
  QVAL   = ifc(IRC_CONFIRMED = 'Y', 'Y', 'N');
  output;
run;

/* ── Step 5: Drop working variable from AE ──────────────────────────────── */
data sdtm.ae;
  set sdtm.ae (drop=IRC_CONFIRMED);
run;

/* ── Step 6: Sort ────────────────────────────────────────────────────────── */
proc sort data=sdtm.ae;    by USUBJID AESEQ; run;
proc sort data=sdtm.suppae; by USUBJID IDVARVAL; run;

/* ── Step 7: QC ──────────────────────────────────────────────────────────── */
%chk_req_vars(ds=sdtm.ae,
  varlist=STUDYID DOMAIN USUBJID AESEQ AETERM AEDECOD AEBODSYS AESEV AESER
          AEREL AEOUT AESTDTC TRTEMFL);

proc freq data=sdtm.ae;
  tables AESEV AESER AEREL AEOUT TRTEMFL / missing;
  title 'AE — QC: Categorical distributions';
run;

/* TEAE count */
proc sql;
  select TRTEMFL, count(*) as N
  from sdtm.ae
  group by TRTEMFL;
quit;

%put NOTE: ae_mapping.sas complete. AE obs=%nobs(sdtm.ae);
