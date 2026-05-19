/*=============================================================================
  Program  : t_14_3_1_ae_summ.sas
  Output   : Table 14.3.1 — Summary of Treatment-Emergent Adverse Events
  Population: Safety (SAFFL='Y'), TEAE (TRTEMFL='Y')
  Study    : NEURO-001 | Author: Anna Ghazaryan | Created: 2026-05-14
=============================================================================*/
%include "&root./macros/setup.sas";
%include "&root./macros/m_denom.sas";

/* ── Denominators ── */
%denom(flag=SAFFL, trtvar=TRT01PN, trtval=1, outmv=n_200);
%denom(flag=SAFFL, trtvar=TRT01PN, trtval=2, outmv=n_400);
%denom(flag=SAFFL, trtvar=TRT01PN, trtval=3, outmv=n_pbo);
%denom(flag=SAFFL, trtvar=TRT01PN, trtval= , outmv=n_tot);

/* ── Base safety/TEAE dataset ── */
data adae_saf;
  set adam.adae;
  where SAFFL='Y' and TRTEMFL='Y';
run;

/* ════════════════════════════════════════════════════════════════════════════
   MACRO: %ae_row — count subjects and compute n (%) for one AE category
   Parameters:
     label   = row label in the table
     where   = additional WHERE clause to filter ADAE (leave blank for any TEAE)
     flag    = occurrence flag variable to use (AOCCFL / AOCCIFL / AOCCSIFL)
     rownum  = sort order
   ════════════════════════════════════════════════════════════════════════════ */
%macro ae_row(label=, where=, flag=AOCCFL, rownum=);
  proc sql noprint;
    %do trt = 1 %to 3;
      select count(distinct USUBJID) into :n_&trt._&rownum. trimmed
      from adae_saf
      where &flag. = 'Y'
      %if &trt. = 1 %then and TRT01PN = 1;
      %else %if &trt. = 2 %then and TRT01PN = 2;
      %else and TRT01PN = 3;
      %if %length(&where.) > 0 %then and (&where.);
      ;
    %end;

    select count(distinct USUBJID) into :n_tot_&rownum. trimmed
    from adae_saf
    where &flag. = 'Y'
    %if %length(&where.) > 0 %then and (&where.);
    ;
  quit;

  /* Compute percentages */
  %let pct1 = %sysevalf(&&&n_1_&rownum.. / &n_200. * 100);
  %let pct2 = %sysevalf(&&&n_2_&rownum.. / &n_400. * 100);
  %let pct3 = %sysevalf(&&&n_3_&rownum.. / &n_pbo. * 100);
  %let pctt = %sysevalf(&&&n_tot_&rownum.. / &n_tot. * 100);

  data _row_&rownum.;
    length ROWLABEL $100 C1 C2 C3 CTOT $20;
    ROWLABEL = "&label.";
    ROWNUM   = &rownum.;
    C1   = catx('', "&&&n_1_&rownum..",   ' (',
                    put(%sysevalf(&pct1.), 5.1), '%)');
    C2   = catx('', "&&&n_2_&rownum..",   ' (',
                    put(%sysevalf(&pct2.), 5.1), '%)');
    C3   = catx('', "&&&n_3_&rownum..",   ' (',
                    put(%sysevalf(&pct3.), 5.1), '%)');
    CTOT = catx('', "&&&n_tot_&rownum..", ' (',
                    put(%sysevalf(&pctt.), 5.1), '%)');
  run;
%mend ae_row;

/* ── Define summary rows ── */
%ae_row(label=Any TEAE,
        where=,
        flag=AOCCFL, rownum=1);

%ae_row(label=TEAE Leading to Discontinuation,
        where=upcase(AEACN) in ('DRUG WITHDRAWN','TREATMENT DISCONTINUED'),
        flag=AOCCFL, rownum=2);

%ae_row(label=Serious TEAE (SAE),
        where=AESER='Y',
        flag=AOCCFL, rownum=3);

%ae_row(label=SAE Related to Study Drug,
        where=AESER='Y' and AEREL='RELATED',
        flag=AOCCFL, rownum=4);

%ae_row(label=TEAE with Fatal Outcome,
        where=AEOUT='FATAL',
        flag=AOCCFL, rownum=5);

%ae_row(label=TEAE of Severe Intensity,
        where=AESEV='SEVERE',
        flag=AOCCFL, rownum=6);

%ae_row(label=TEAE of Moderate Intensity,
        where=AESEV='MODERATE',
        flag=AOCCFL, rownum=7);

%ae_row(label=%str(MS Relapse (IRC-Confirmed)),
        where=MSRELAPFL='Y' and IRCADJFL='Y',
        flag=AOCCFL, rownum=8);

%ae_row(label=Neurological TEAEs (Nervous System Disorders),
        where=AEBODSYS='Nervous System Disorders',
        flag=AOCCIFL, rownum=9);

/* ── Stack rows ── */
data ae_summ_table;
  set _row_1 _row_2 _row_3 _row_4 _row_5
      _row_6 _row_7 _row_8 _row_9;
run;

/* ── Report ── */
ods rtf file="&outpath./t_14_3_1_ae_summ.rtf" style=journal bodytitle;

title1 j=c "Table 14.3.1";
title2 j=c "Summary of Treatment-Emergent Adverse Events";
title3 j=c "Safety Population — Study NEURO-001";

footnote1 j=l "TEAE = Treatment-Emergent Adverse Event (onset on or after first dose date).";
footnote2 j=l "SAE  = Serious Adverse Event.";
footnote3 j=l "MS relapse counts based on IRC-adjudicated confirmed relapses.";
footnote4 j=l "Subjects counted once per row regardless of number of events.";
footnote5 j=l "Program: t_14_3_1_ae_summ.sas   Date: &sysdate9.";

proc report data=ae_summ_table nowd headline headskip;
  column ROWNUM ROWLABEL C1 C2 C3 CTOT;
  define ROWNUM   / order  noprint;
  define ROWLABEL / display "Adverse Event Category"      width=42 style=[just=l];
  define C1       / display "NeuroMod-X 200mg^n(N=&n_200.)" width=18 style=[just=c];
  define C2       / display "NeuroMod-X 400mg^n(N=&n_400.)" width=18 style=[just=c];
  define C3       / display "Placebo^n(N=&n_pbo.)"          width=16 style=[just=c];
  define CTOT     / display "Total^n(N=&n_tot.)"            width=14 style=[just=c];
run;

ods rtf close;
%put NOTE: t_14_3_1_ae_summ.sas complete.;
