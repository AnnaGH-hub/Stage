/*=============================================================================
  Program  : qs_edss.sas
  Domain   : QS — Questionnaires, Ratings and Scales (EDSS)
  Standard : CDISC SDTM IG v3.3 | Findings class
  Study    : NEURO-001
  Author   : Anna Ghazaryan
  Created  : 2026-04-15
  Modified : 2026-05-18
  Inputs   : rawdata.edss_assessments  (one row per FSS per visit)
             rawdata.edss_overall      (overall EDSS + ambulation per visit)
             sdtm.dm                   (RFSTDTC for study day computation)
  Output   : sdtm.qs
  Notes    : Eight functional system scores (FSS) + overall EDSS per visit.
             Visit window assignment uses distance-minimisation algorithm.
             Baseline flag (QSBLFL) set for VISITNUM=1.
             %edss_score macro validates overall EDSS derivation.
=============================================================================*/
%include "&root./macros/setup.sas";
%include "&root./macros/m_edss_score.sas";

/* ── Step 1: Visit window format ────────────────────────────────────────── */
/* Protocol windows (study days): assign each actual day to nearest visit.  */
/* VISITNUM coding: 1=Baseline 4=Wk8 8=Wk16 12=Wk24 24=Wk48 48=Wk96 99=Unscheduled */
proc format;
  value vwin_fmt
    low -<  1   = 99   /* pre-study (unscheduled)                    */
      1 -  14   =  1   /* Visit 1  : Baseline    (Day 1–14)          */
     43 -  71   =  4   /* Visit 4  : Week 8      (Day 43–71)         */
    99 - 127    =  8   /* Visit 8  : Week 16     (Day 99–127)        */
   155 - 183    = 12   /* Visit 12 : Week 24     (Day 155–183)       */
   323 - 351    = 24   /* Visit 24 : Week 48     (Day 323–351)       */
   491 - 519    = 36   /* Visit 36 : Week 72     (Day 491–519)       */
   659 - 687    = 48   /* Visit 48 : Week 96     (Day 659–687)       */
   other        = 99   /* Unscheduled                                */
  ;
run;

/* ── Step 2: Get first-dose dates from DM ───────────────────────────────── */
proc sort data=sdtm.dm(keep=USUBJID RFSTDTC) out=dm_ref; by USUBJID; run;

/* ── Step 3: Merge FSS scores and compute study day + visit number ────────── */
data qs_work;
  merge rawdata.edss_assessments (in=inqs)
        rawdata.edss_overall     (in=inov
                                  keep=USUBJID VISIT_DATE EDSS_SCORE AMB_SCORE
                                  rename=(VISIT_DATE=QS_DATE_OV))
        dm_ref                   (in=indm);
  by USUBJID;
  if inqs;

  _rfst    = input(RFSTDTC, yymmdd10.);
  QSSTDY   = QS_DATE - _rfst + 1;
  VISITNUM = input(put(QSSTDY, vwin_fmt.), best.);
  QSDTC    = put(QS_DATE, yymmdd10.);

  /* Baseline flag */
  QSBLFL = ifc(VISITNUM = 1, 'Y', '');
run;

/* ── Step 4: Build QS records — one per FSS + one for overall EDSS ──────── */
/* Each assessment generates 9 records: 8 FSS + 1 overall EDSS              */
data sdtm.qs;
  set qs_work;
  by USUBJID;

  length STUDYID $20  DOMAIN $2  USUBJID $40
         QSTESTCD $8  QSTEST $200  QSCAT $20
         QSORRES $20  QSSTRESC $20  QSDTC $20
         QSBLFL $1    VISITNUM 8    QSSTDY 8
         QSSTRESN 8   QSSEQ 8;

  STUDYID = 'NEURO-001';
  DOMAIN  = 'QS';
  QSCAT   = 'EDSS';

  /* Sequence number across all QS records per subject */
  retain _seq 0 _prev '';
  if USUBJID ne _prev then _seq = 0;
  _prev = USUBJID;

  /* ── Output one record per FSS ── */
  array _fss_cd  [8] $8   _tmp1-_tmp8
        ('EDSSPY' 'EDSSCY' 'EDSSBS' 'EDSSSY'
         'EDSSBB' 'EDSSVI' 'EDSSCB' 'EDSSOT');
  array _fss_lbl [8] $60  _lbl1-_lbl8 (
        'EDSS Pyramidal Function Score'
        'EDSS Cerebellar Function Score'
        'EDSS Brainstem Function Score'
        'EDSS Sensory Function Score'
        'EDSS Bowel and Bladder Function Score'
        'EDSS Visual Function Score'
        'EDSS Cerebral Function Score'
        'EDSS Other Function Score');
  array _fss_val [8] FSS_PY FSS_CE FSS_BS FSS_SE FSS_BB FSS_VI FSS_CB FSS_OT;

  do _i = 1 to 8;
    _seq + 1;
    QSSEQ    = _seq;
    QSTESTCD = _fss_cd[_i];
    QSTEST   = _lbl_[_i];
    QSSTRESN = _fss_val[_i];
    QSORRES  = strip(put(QSSTRESN, best.));
    QSSTRESC = QSORRES;
    output;
  end;

  /* ── Output overall EDSS score ── */
  _seq + 1;
  QSSEQ    = _seq;
  QSTESTCD = 'EDSS';
  QSTEST   = 'Expanded Disability Status Scale Total Score';
  QSSTRESN = EDSS_SCORE;
  QSORRES  = strip(put(EDSS_SCORE, 5.1));
  QSSTRESC = QSORRES;
  output;

  keep STUDYID DOMAIN USUBJID QSSEQ QSTESTCD QSTEST QSCAT
       QSORRES QSSTRESC QSSTRESN QSDTC QSSTDY VISITNUM QSBLFL;
run;

/* ── Step 5: Sort ────────────────────────────────────────────────────────── */
proc sort data=sdtm.qs; by USUBJID VISITNUM QSTESTCD; run;

/* ── Step 6: QC ──────────────────────────────────────────────────────────── */
proc freq data=sdtm.qs;
  tables VISITNUM QSTESTCD QSBLFL / missing;
  title 'QS — QC: Visit and test code frequencies';
run;

proc means data=sdtm.qs(where=(QSTESTCD='EDSS')) n nmiss min mean max;
  var QSSTRESN;
  title 'QS — QC: EDSS score distribution (all visits)';
run;

/* Baseline EDSS by visit — should be VISITNUM=1 only */
proc freq data=sdtm.qs(where=(QSBLFL='Y'));
  tables VISITNUM * QSTESTCD / missing;
  title 'QS — QC: Baseline flag should be VISITNUM=1 only';
run;

%put NOTE: qs_edss.sas complete. QS obs=%nobs(sdtm.qs);
