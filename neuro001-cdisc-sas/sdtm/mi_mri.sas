/*=============================================================================
  Program  : mi_mri.sas
  Domain   : MI — Microscopic Findings (repurposed for MRI imaging data)
  Standard : CDISC SDTM IG v3.3 | Findings class
  Study    : NEURO-001
  Author   : Anna Ghazaryan
  Created  : 2026-04-16
  Modified : 2026-05-18
  Input    : rawdata.mri_data  (central imaging lab deliverable)
             sdtm.dm           (RFSTDTC)
  Output   : sdtm.mi
  Notes    : Three measures per scan: Gd+ T1 count (MSGDCNT),
             New/enlarging T2 count (MSLT2CNT), T2 lesion volume (MSLT2VOL).
             CRITICAL: zero count (0) must be explicitly stored as MISTRESC='0'
             MISTRESN=0.  Missing scan stored as MISTRESC='' MISTRESN=.
             %chk_mi_missing run post-creation for QC.
=============================================================================*/
%include "&root./macros/setup.sas";
%include "&root./macros/m_chk_mi.sas";

/* ── Step 1: Get first-dose dates ───────────────────────────────────────── */
proc sort data=sdtm.dm(keep=USUBJID RFSTDTC) out=dm_ref; by USUBJID; run;

/* ── Step 2: Merge MRI data with DM ─────────────────────────────────────── */
data mi_work;
  merge rawdata.mri_data (in=inmi)
        dm_ref           (in=indm);
  by USUBJID;
  if inmi;
  _rfst  = input(RFSTDTC, yymmdd10.);
  MISTDY = SCAN_DATE - _rfst + 1;
  /* Visit window: Baseline=1, Week24=12, Week48=24, Week96=48 */
  VISITNUM = input(put(MISTDY, vwin_fmt.), best.);
  MIDTC    = put(SCAN_DATE, yymmdd10.);
run;

/* ── Step 3: Create MI records — one per measure per scan ───────────────── */
data sdtm.mi;
  set mi_work;

  length STUDYID $20  DOMAIN $2  USUBJID $40
         MITESTCD $8  MITEST $200 MICAT $20
         MISTRESC $20 MIDTC $20
         MIBLFL $1;

  STUDYID = 'NEURO-001';
  DOMAIN  = 'MI';
  MICAT   = 'MRI';
  MIBLFL  = ifc(VISITNUM = 1, 'Y', '');

  retain _seq 0 _prev '';
  if USUBJID ne _prev then _seq = 0;
  _prev = USUBJID;

  /* ─── Record 1: Gd+ T1 lesion count ─────────────────────────────────── */
  _seq + 1;  MISEQ = _seq;
  MITESTCD = 'MSGDCNT';
  MITEST   = 'Number of Gadolinium-Enhancing T1 Lesions';
  /* CRITICAL zero vs missing handling */
  if GD_COUNT ne . then do;
    MISTRESN = GD_COUNT;
    MISTRESC = strip(put(GD_COUNT, best.));
  end;
  else do;
    MISTRESN = .;
    MISTRESC = '';   /* scan not performed or result unavailable */
  end;
  output;

  /* ─── Record 2: New/enlarging T2 lesion count ────────────────────────── */
  _seq + 1;  MISEQ = _seq;
  MITESTCD = 'MSLT2CNT';
  MITEST   = 'Number of New or Newly Enlarging T2 Lesions';
  if T2_NEW_COUNT ne . then do;
    MISTRESN = T2_NEW_COUNT;
    MISTRESC = strip(put(T2_NEW_COUNT, best.));
  end;
  else do;
    MISTRESN = .;
    MISTRESC = '';
  end;
  output;

  /* ─── Record 3: T2 lesion volume (cm³) ──────────────────────────────── */
  _seq + 1;  MISEQ = _seq;
  MITESTCD = 'MSLT2VOL';
  MITEST   = 'Total T2 Lesion Volume (cm3)';
  MISTRESU = 'cm3';
  if T2_VOLUME ne . then do;
    MISTRESN = T2_VOLUME;
    MISTRESC = strip(put(T2_VOLUME, 8.2));
  end;
  else do;
    MISTRESN = .;
    MISTRESC = '';
  end;
  output;

  keep STUDYID DOMAIN USUBJID MISEQ MITESTCD MITEST MICAT
       MISTRESC MISTRESN MISTRESU MIDTC MISTDY VISITNUM MIBLFL;
run;

/* ── Step 4: Sort ────────────────────────────────────────────────────────── */
proc sort data=sdtm.mi; by USUBJID VISITNUM MITESTCD; run;

/* ── Step 5: MRI-specific QC — zero vs missing check ────────────────────── */
%chk_mi_missing(ds=sdtm.mi, out=work.mi_qc_log);

/* ── Step 6: Standard QC ─────────────────────────────────────────────────── */
proc freq data=sdtm.mi;
  tables MITESTCD * VISITNUM / missing;
  title 'MI — QC: Test code by visit';
run;

proc means data=sdtm.mi(where=(MISTRESN ne .)) n nmiss min mean max;
  var MISTRESN;
  class MITESTCD VISITNUM;
  title 'MI — QC: MRI measure distributions';
run;

%put NOTE: mi_mri.sas complete. MI obs=%nobs(sdtm.mi);
