/*=============================================================================
  Program  : t_14_2_3_mri.sas
  Output   : Table 14.2.3 — MRI Activity Endpoints at Week 96
  Models   : Gd+ T1 count — negative binomial (PROC GENMOD, DIST=NEGBIN)
             T2 new count  — negative binomial
             T2 volume     — ANCOVA (PROC MIXED, change from baseline)
  Population: Safety (SAFFL='Y') with non-missing Week 96 MRI scan
  Study    : NEURO-001 | Author: Anna Ghazaryan | Created: 2026-05-12
=============================================================================*/
%include "&root./macros/setup.sas";
%include "&root./macros/m_denom.sas";

/* ── Denominators: Safety population ── */
%denom(flag=SAFFL, trtvar=TRT01PN, trtval=1, outmv=n_200);
%denom(flag=SAFFL, trtvar=TRT01PN, trtval=2, outmv=n_400);
%denom(flag=SAFFL, trtvar=TRT01PN, trtval=3, outmv=n_pbo);

/* ── Extract MRI endpoints at Week 96 (VISITNUM=48) ── */
data mri_wk96;
  set adam.adeff;
  where SAFFL='Y' and PARAMCD in ('T1GDCNT','T2NEWCNT','T2VOL')
    and VISITNUM=48 and ABLFL ne 'Y';   /* post-baseline Week 96 */
run;

/* ── Observed summary: n, median, mean (SD) ── */
proc means data=mri_wk96 noprint;
  class TRT01PN TRT01P PARAMCD;
  var AVAL CHG;
  output out=mri_obs(drop=_type_ _freq_)
    n=N nmiss=NMISS mean=MEAN std=STD median=MEDIAN min=MIN max=MAX;
run;

data mri_obs2;
  set mri_obs(where=(TRT01PN ne .));
  MEAN_SD = catx('', put(MEAN,6.2), ' (', put(STD,5.2), ')');
  MEDIAN_ = put(MEDIAN, 6.2);
run;

/* ════════════════════════════════════════════════════════════════════════════
   MODEL 1: Gd+ T1 lesion count — negative binomial
   Offset: log(scan count) — all subjects have same number of scans here
   ════════════════════════════════════════════════════════════════════════════ */
data gd_model;
  set mri_wk96(where=(PARAMCD='T1GDCNT' and AVAL ne .));
  /* Count must be non-negative integer */
  GD_COUNT = round(AVAL, 1);
  PREDMT_N = ifc(PREDMT='Y', 1, 0);
  BEEDSS_N = ifc(BASEEDSC='4.0-5.5', 1, 0);
run;

proc genmod data=gd_model;
  class TRT01PN (ref='3') BASEEDSC (ref='<4.0') PREDMT (ref='N');
  model GD_COUNT = TRT01PN BASEEDSC PREDMT / dist=negbin link=log;
  estimate 'NMX200 vs PBO' TRT01PN  1 0 -1 / exp alpha=0.05;
  estimate 'NMX400 vs PBO' TRT01PN  0 1 -1 / exp alpha=0.05;
  ods output Estimates=gd_model_est;
run;

data gd_model_est2;
  set gd_model_est;
  RR     = exp(Estimate);
  RR_LCL = exp(LBetaEstimate);
  RR_UCL = exp(UBetaEstimate);
  PARAM  = 'Gd+ T1 Lesion Count';
  keep Label PARAM RR RR_LCL RR_UCL ProbChiSq;
run;

/* ════════════════════════════════════════════════════════════════════════════
   MODEL 2: Cumulative new/enlarging T2 lesion count — negative binomial
   ════════════════════════════════════════════════════════════════════════════ */
/* Cumulative T2: sum across all post-baseline visits per subject */
proc sql;
  create table t2_cum as
  select USUBJID, TRT01PN, TRT01P, BASEEDSC, PREDMT, SAFFL,
         sum(AVAL)  as T2_CUMCNT label='Cumulative New/Enlarging T2 Lesions'
  from adam.adeff
  where SAFFL='Y' and PARAMCD='T2NEWCNT' and ABLFL ne 'Y' and AVAL ne .
  group by USUBJID, TRT01PN, TRT01P, BASEEDSC, PREDMT, SAFFL;
quit;

proc genmod data=t2_cum;
  class TRT01PN (ref='3') BASEEDSC (ref='<4.0') PREDMT (ref='N');
  model T2_CUMCNT = TRT01PN BASEEDSC PREDMT / dist=negbin link=log;
  estimate 'NMX200 vs PBO' TRT01PN  1 0 -1 / exp alpha=0.05;
  estimate 'NMX400 vs PBO' TRT01PN  0 1 -1 / exp alpha=0.05;
  ods output Estimates=t2_model_est;
run;

data t2_model_est2;
  set t2_model_est;
  RR     = exp(Estimate);
  RR_LCL = exp(LBetaEstimate);
  RR_UCL = exp(UBetaEstimate);
  PARAM  = 'Cumulative New/Enlarging T2 Lesions';
  keep Label PARAM RR RR_LCL RR_UCL ProbChiSq;
run;

/* ════════════════════════════════════════════════════════════════════════════
   MODEL 3: T2 lesion volume change from baseline — ANCOVA (PROC MIXED)
   ════════════════════════════════════════════════════════════════════════════ */
data t2vol_model;
  set mri_wk96(where=(PARAMCD='T2VOL' and CHG ne . and BASE ne .));
  PREDMT_N = ifc(PREDMT='Y', 1, 0);
run;

proc mixed data=t2vol_model;
  class TRT01PN (ref='3') BASEEDSC (ref='<4.0') PREDMT (ref='N');
  model CHG = TRT01PN BASE BASEEDSC PREDMT / solution ddfm=kr;
  lsmeans TRT01PN / pdiff cl alpha=0.05;
  ods output Diffs=t2vol_diffs LSMeans=t2vol_lsm;
run;

/* ════════════════════════════════════════════════════════════════════════════
   REPORT
   ════════════════════════════════════════════════════════════════════════════ */
ods rtf file="&outpath./t_14_2_3_mri.rtf" style=journal bodytitle;

title1 j=c "Table 14.2.3";
title2 j=c "MRI Activity Endpoints at Week 96";
title3 j=c "Safety Population — Study NEURO-001";

footnote1 j=l "Gd+ T1 and T2 lesion counts: negative binomial regression model.";
footnote2 j=l "T2 lesion volume change: ANCOVA with baseline as covariate.";
footnote3 j=l "Covariates: treatment, baseline EDSS category, prior DMT.";
footnote4 j=l "Subjects with missing Week 96 MRI excluded from primary analysis.";
footnote5 j=l "RR = rate ratio vs placebo. LS Mean Diff = least-squares mean difference.";
footnote6 j=l "Program: t_14_2_3_mri.sas   Date: &sysdate9.";

/* Section 1: Observed summary */
title5 j=l "Observed Summary";
proc report data=mri_obs2(where=(PARAMCD in ('T1GDCNT','T2NEWCNT','T2VOL')))
            nowd headline headskip;
  column TRT01P PARAMCD N MEAN_SD MEDIAN_;
  define TRT01P   / group   "Treatment"              width=20;
  define PARAMCD  / group   "Endpoint"               width=12;
  define N        / display "n"                      width=6   style=[just=c];
  define MEAN_SD  / display "Mean (SD)"              width=16  style=[just=c];
  define MEDIAN_  / display "Median"                 width=10  style=[just=c];
run;

/* Section 2: Model-based results */
title5 j=l "Model-Based Rate Ratios (Active vs Placebo)";
data model_combined;
  set gd_model_est2 t2_model_est2;
run;

proc report data=model_combined nowd headline headskip;
  column PARAM Label RR RR_LCL RR_UCL ProbChiSq;
  define PARAM     / group   "Endpoint"         width=30 style=[just=l];
  define Label     / display "Comparison"       width=20 style=[just=l];
  define RR        / display "Rate Ratio"       width=11 style=[just=c] format=5.3;
  define RR_LCL    / display "95% CI^nLower"    width=11 style=[just=c] format=5.3;
  define RR_UCL    / display "95% CI^nUpper"    width=11 style=[just=c] format=5.3;
  define ProbChiSq / display "p-value"          width=10 style=[just=c] format=6.4;
run;

ods rtf close;
%put NOTE: t_14_2_3_mri.sas complete.;
