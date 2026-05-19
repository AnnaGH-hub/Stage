/*=============================================================================
  Program  : t_14_1_demog.sas
  Output   : Table 14.1 — Summary of Demographics and Baseline Characteristics
  Population: Intent-to-Treat (ITTFL='Y')
  Study    : NEURO-001
  Author   : Anna Ghazaryan
  Created  : 2026-05-05
  Modified : 2026-05-25
=============================================================================*/
%include "&root./macros/setup.sas";
%include "&root./macros/m_denom.sas";

/* ── Population denominators by treatment arm ── */
%denom(flag=ITTFL, trtvar=TRT01PN, trtval=1, outmv=n_200);
%denom(flag=ITTFL, trtvar=TRT01PN, trtval=2, outmv=n_400);
%denom(flag=ITTFL, trtvar=TRT01PN, trtval=3, outmv=n_pbo);
%denom(flag=ITTFL, trtvar=TRT01PN, trtval= , outmv=n_tot);

%put NOTE: Denominators — NMX200=&n_200. NMX400=&n_400. PBO=&n_pbo. TOTAL=&n_tot.;

/* ── ITT dataset ── */
data adsl_itt;
  set adam.adsl(where=(ITTFL='Y'));
run;

/* ══════════════════════════════════════════════════════════════════════════
   SECTION 1: Continuous variables — AGE, BASEEDSS, NRELYR1
   ══════════════════════════════════════════════════════════════════════════ */
%macro cont_stats(var=, label=, fmt=5.1, pop=adsl_itt);
  proc means data=&pop. noprint;
    class TRT01PN;
    var &var.;
    output out=_stats_&var.(drop=_type_ _freq_)
      n=N nmiss=NMISS mean=MEAN std=STD min=MIN max=MAX median=MEDIAN;
  run;

  data _stats_&var.;
    set _stats_&var.;
    CHARACTERISTIC = "&label.";
    STAT_LABEL     = 'Mean (SD) [Min, Max]';
    /* Format mean (SD) [min, max] */
    STAT_VALUE = catx('', put(MEAN,&fmt.), ' (', put(STD,&fmt.), ')',
                         ' [', put(MIN,&fmt.), ', ', put(MAX,&fmt.), ']');
    SORT_ORDER = 1;
    keep TRT01PN CHARACTERISTIC STAT_LABEL STAT_VALUE SORT_ORDER;
  run;
%mend cont_stats;

%cont_stats(var=AGE,      label=Age (years));
%cont_stats(var=BASEEDSS, label=Baseline EDSS Score);
%cont_stats(var=NRELYR1,  label=Relapses in Prior 12 Months, fmt=4.1);

/* ══════════════════════════════════════════════════════════════════════════
   SECTION 2: Categorical variables
   ══════════════════════════════════════════════════════════════════════════ */
%macro cat_stats(var=, label=, pop=adsl_itt);
  proc freq data=&pop. noprint;
    tables TRT01PN * &var. / out=_freq_&var.(keep=TRT01PN &var. COUNT PERCENT);
  run;
  data _cat_&var.;
    set _freq_&var.;
    CHARACTERISTIC = "&label.";
    STAT_LABEL     = strip(&var.);
    STAT_VALUE     = catx('', put(COUNT,3.0), ' (', put(PERCENT,5.1), '%)');
    SORT_ORDER     = 2;
    keep TRT01PN CHARACTERISTIC STAT_LABEL STAT_VALUE SORT_ORDER;
  run;
%mend cat_stats;

%cat_stats(var=SEX,      label=Sex);
%cat_stats(var=RACE,     label=Race);
%cat_stats(var=ETHNIC,   label=Ethnicity);
%cat_stats(var=BASEEDSC, label=Baseline EDSS Category);
%cat_stats(var=PREDMT,   label=Prior Disease-Modifying Therapy);

/* ══════════════════════════════════════════════════════════════════════════
   SECTION 3: Stack all and produce PROC REPORT output
   ══════════════════════════════════════════════════════════════════════════ */
data demog_all;
  set _stats_AGE _stats_BASEEDSS _stats_NRELYR1
      _cat_SEX _cat_RACE _cat_ETHNIC _cat_BASEEDSC _cat_PREDMT;
run;

/* Transpose to wide format: one column per treatment arm */
proc sort data=demog_all; by CHARACTERISTIC STAT_LABEL TRT01PN; run;

proc transpose data=demog_all out=demog_wide(drop=_name_) prefix=TRT;
  by CHARACTERISTIC STAT_LABEL;
  id TRT01PN;
  var STAT_VALUE;
run;

/* ── ODS output ── */
ods rtf file="&outpath./t_14_1_demog.rtf"
        style=journal bodytitle;

title1 j=c "Table 14.1";
title2 j=c "Summary of Demographics and Baseline Characteristics";
title3 j=c "Intent-to-Treat Population";
title4 j=c "Study NEURO-001";

footnote1 j=l "Notes: Continuous variables presented as Mean (SD) [Min, Max].";
footnote2 j=l "       Categorical variables presented as n (%).";
footnote3 j=l "EDSS = Expanded Disability Status Scale; DMT = Disease-Modifying Therapy.";
footnote4 j=l "Program: t_14_1_demog.sas   Date: &sysdate9.   Time: &systime.";

proc report data=demog_wide nowd headline headskip missing;
  column CHARACTERISTIC STAT_LABEL TRT1 TRT2 TRT3;
  define CHARACTERISTIC / group    "Characteristic"        width=30 style=[just=l];
  define STAT_LABEL      / display "Category / Statistic"  width=25 style=[just=l];
  define TRT1            / display "NeuroMod-X 200mg^n(N=&n_200.)"
                                                            width=18 style=[just=c];
  define TRT2            / display "NeuroMod-X 400mg^n(N=&n_400.)"
                                                            width=18 style=[just=c];
  define TRT3            / display "Placebo^n(N=&n_pbo.)"  width=18 style=[just=c];
  break after CHARACTERISTIC / skip;
run;

ods rtf close;
%put NOTE: t_14_1_demog.sas complete.;
