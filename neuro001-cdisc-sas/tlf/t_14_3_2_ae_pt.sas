/*=============================================================================
  Program  : t_14_3_2_ae_pt.sas
  Output   : Table 14.3.2 — TEAEs by MedDRA System Organ Class and
             Preferred Term (>=2% incidence in any arm)
  Population: Safety (SAFFL='Y'), TEAE (TRTEMFL='Y')
  Study    : NEURO-001 | Author: Anna Ghazaryan | Created: 2026-05-16
=============================================================================*/
%include "&root./macros/setup.sas";
%include "&root./macros/m_denom.sas";

%denom(flag=SAFFL, trtvar=TRT01PN, trtval=1, outmv=n_200);
%denom(flag=SAFFL, trtvar=TRT01PN, trtval=2, outmv=n_400);
%denom(flag=SAFFL, trtvar=TRT01PN, trtval=3, outmv=n_pbo);

/* ── Safety/TEAE records ── */
data adae_saf;
  set adam.adae;
  where SAFFL='Y' and TRTEMFL='Y';
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 1: SOC-level counts (AOCCIFL — first occurrence within SOC)
   ════════════════════════════════════════════════════════════════════════════ */
proc freq data=adae_saf(where=(AOCCIFL='Y')) noprint;
  tables TRT01PN * AEBODSYS / out=soc_freq(keep=TRT01PN AEBODSYS COUNT PERCENT);
run;

proc transpose data=soc_freq out=soc_wide(drop=_name_) prefix=TRT;
  by AEBODSYS;
  id TRT01PN;
  var COUNT;
run;

data soc_wide2;
  set soc_wide;
  length ROW_TYPE $3;
  ROW_TYPE = 'SOC';
  AEDECOD  = '';   /* blank for SOC rows */
  /* n (%) per arm */
  array trtn[3] TRT1 TRT2 TRT3;
  array denom[3] _temporary_ (&n_200. &n_400. &n_pbo.);
  array col[3]  $20 C1 C2 C3;
  do i=1 to 3;
    if trtn[i] = . then trtn[i] = 0;
    col[i] = catx('', put(trtn[i],3.), ' (',
                      put(trtn[i]/denom[i]*100, 4.1), '%)');
  end;
  drop i TRT1 TRT2 TRT3;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 2: PT-level counts (AOCCSIFL — first occurrence of PT)
   ════════════════════════════════════════════════════════════════════════════ */
proc freq data=adae_saf(where=(AOCCSIFL='Y')) noprint;
  tables TRT01PN * AEBODSYS * AEDECOD /
    out=pt_freq(keep=TRT01PN AEBODSYS AEDECOD COUNT PERCENT);
run;

proc transpose data=pt_freq out=pt_wide(drop=_name_) prefix=TRT;
  by AEBODSYS AEDECOD;
  id TRT01PN;
  var COUNT;
run;

data pt_wide2;
  set pt_wide;
  length ROW_TYPE $3;
  ROW_TYPE = 'PT';
  array trtn[3] TRT1 TRT2 TRT3;
  array denom[3] _temporary_ (&n_200. &n_400. &n_pbo.);
  array col[3]  $20 C1 C2 C3;
  do i=1 to 3;
    if trtn[i]=. then trtn[i]=0;
    col[i] = catx('', put(trtn[i],3.), ' (',
                      put(trtn[i]/denom[i]*100, 4.1), '%)');
  end;
  /* Max percentage across arms (for >= 2% filter) */
  MAXPCT = max(trtn[1]/denom[1]*100,
               trtn[2]/denom[2]*100,
               trtn[3]/denom[3]*100);
  drop i TRT1 TRT2 TRT3;
run;

/* ── Apply >=2% filter at PT level ── */
data pt_wide3;
  set pt_wide2;
  where MAXPCT >= 2.0;
run;

/* ── Get SOC rows only for SOCs that have at least one qualifying PT ── */
proc sort data=pt_wide3 nodupkey out=soc_keep(keep=AEBODSYS);
  by AEBODSYS;
run;

data soc_wide3;
  merge soc_wide2 (in=insoc)
        soc_keep  (in=inkeep);
  by AEBODSYS;
  if insoc and inkeep;
run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 3: Stack SOC and PT rows, sort for display
   ════════════════════════════════════════════════════════════════════════════ */
data ae_pt_table;
  set soc_wide3 (in=insoc) pt_wide3 (in=inpt);
  /* Sort: SOC alphabetically, then PTs nested within SOC */
  SOC_SORT = AEBODSYS;
  PT_SORT  = ifc(ROW_TYPE='SOC', '0', AEDECOD);   /* SOC rows sort first */
run;

proc sort data=ae_pt_table; by SOC_SORT ROW_TYPE PT_SORT; run;

/* ════════════════════════════════════════════════════════════════════════════
   STEP 4: Report
   ════════════════════════════════════════════════════════════════════════════ */
ods rtf file="&outpath./t_14_3_2_ae_pt.rtf" style=journal bodytitle;

title1 j=c "Table 14.3.2";
title2 j=c "Treatment-Emergent Adverse Events by MedDRA System Organ Class";
title3 j=c "and Preferred Term (>=2% Incidence in Any Treatment Arm)";
title4 j=c "Safety Population — Study NEURO-001";

footnote1 j=l "MedDRA v26.0 coding. SOC = System Organ Class; PT = Preferred Term.";
footnote2 j=l "SOC rows: subjects counted once per SOC (first occurrence within SOC).";
footnote3 j=l "PT rows: subjects counted once per PT (first occurrence of PT).";
footnote4 j=l "PTs with <2% incidence in all arms are excluded.";
footnote5 j=l "Program: t_14_3_2_ae_pt.sas   Date: &sysdate9.";

proc report data=ae_pt_table nowd headline headskip missing;
  column SOC_SORT PT_SORT ROW_TYPE AEBODSYS AEDECOD C1 C2 C3;
  define SOC_SORT  / order  noprint;
  define PT_SORT   / order  noprint;
  define ROW_TYPE  / order  noprint;
  define AEBODSYS  / display "System Organ Class"             width=36
                     style(column)=[font_weight=bold just=l];
  define AEDECOD   / display "  Preferred Term"               width=36
                     style(column)=[just=l];
  define C1        / display "NeuroMod-X 200mg^n(N=&n_200.)"  width=18 style=[just=c];
  define C2        / display "NeuroMod-X 400mg^n(N=&n_400.)"  width=18 style=[just=c];
  define C3        / display "Placebo^n(N=&n_pbo.)"           width=16 style=[just=c];

  /* For SOC rows: display SOC in bold, clear PT column */
  compute AEDECOD;
    if ROW_TYPE='SOC' then AEDECOD='';
  endcomp;
  compute AEBODSYS;
    if ROW_TYPE='PT' then AEBODSYS='';
  endcomp;

  break after SOC_SORT / skip;
run;

ods rtf close;
%put NOTE: t_14_3_2_ae_pt.sas complete.;
