/*=============================================================================
  Program  : t_14_2_1_arr.sas
  Output   : Table 14.2.1 — Primary Efficacy Analysis: Annualised Relapse Rate
  Model    : Negative binomial regression (PROC GENMOD, DIST=NEGBIN)
             Offset: log(TARISK/365.25)
             Covariates: TRT01PN, BASEEDSC, PREDMT
  Population: Intent-to-Treat (ITTFL='Y')
  Study    : NEURO-001 | Author: Anna Ghazaryan | Created: 2026-05-08
=============================================================================*/
%include "&root./macros/setup.sas";
%include "&root./macros/m_denom.sas";

%denom(flag=ITTFL, trtvar=TRT01PN, trtval=1, outmv=n_200);
%denom(flag=ITTFL, trtvar=TRT01PN, trtval=2, outmv=n_400);
%denom(flag=ITTFL, trtvar=TRT01PN, trtval=3, outmv=n_pbo);

/* ── Input data: one row per ITT subject with ARR components ── */
proc sort data=adam.adeff(where=(ITTFL='Y' and PARAMCD in ('ARR','NRELPS','TARISK')))
          out=eff_arr;
  by USUBJID PARAMCD;
run;

proc transpose data=eff_arr out=arr_wide(drop=_name_) prefix=V_;
  by USUBJID TRT01PN TRT01P BASEEDSC PREDMT;
  id PARAMCD;
  var AVAL;
run;

data arr_model_input;
  set arr_wide;
  rename V_ARR=ARR V_NRELPS=NRELPS V_TARISK=TARISK;
  /* Offset variable: log(person-years at risk) */
  if V_TARISK > 0 then LOG_TAR = log(V_TARISK / 365.25);
  else                 LOG_TAR = .;

  /* Binary covariates */
  PREDMT_N  = ifc(PREDMT='Y', 1, 0);
  BEEDSS_N  = ifc(BASEEDSC='4.0-5.5', 1, 0);
run;

/* ── Observed summaries ── */
proc means data=arr_model_input noprint;
  class TRT01PN TRT01P;
  var ARR NRELPS TARISK;
  output out=obs_summ(drop=_type_ _freq_)
    n=N sum(NRELPS)=TOTAL_REL sum(TARISK)=TOTAL_TAR
    mean(ARR)=MEAN_ARR;
run;

data obs_summ2;
  set obs_summ(where=(TRT01PN ne .));
  OBS_ARR = TOTAL_REL / (TOTAL_TAR / 365.25);
run;

/* ── Negative binomial regression ── */
proc genmod data=arr_model_input(where=(LOG_TAR ne .))
            descending;
  class TRT01PN (ref='3') BASEEDSC (ref='<4.0') PREDMT (ref='N');
  model NRELPS = TRT01PN BASEEDSC PREDMT / dist=negbin link=log offset=LOG_TAR;
  estimate 'NMX200 vs PBO' TRT01PN  1 0 -1 / exp alpha=0.05;
  estimate 'NMX400 vs PBO' TRT01PN  0 1 -1 / exp alpha=0.05;
  ods output Estimates=model_estimates ParameterEstimates=model_params;
run;

/* ── Format model output ── */
data arr_results;
  set model_estimates;
  /* Rate ratio = exp(estimate), 95% CI */
  RR      = exp(Estimate);
  RR_LCL  = exp(LBetaEstimate);
  RR_UCL  = exp(UBetaEstimate);
  PCTRED  = (1 - RR) * 100;
  keep Label RR RR_LCL RR_UCL ProbChiSq PCTRED;
run;

/* ── Produce table ── */
ods rtf file="&outpath./t_14_2_1_arr.rtf" style=journal bodytitle;

title1 j=c "Table 14.2.1";
title2 j=c "Primary Efficacy Analysis: Annualised Relapse Rate at Week 96";
title3 j=c "Negative Binomial Regression Model";
title4 j=c "Intent-to-Treat Population — Study NEURO-001";

footnote1 j=l "ARR = Annualised Relapse Rate = confirmed relapses / person-years at risk.";
footnote2 j=l "Model: PROC GENMOD, DIST=NEGBIN, LINK=LOG. Offset=log(time at risk in years).";
footnote3 j=l "Covariates: treatment arm, baseline EDSS category, prior DMT use.";
footnote4 j=l "Rate ratio < 1 favours active treatment. *p<0.05; **p<0.01; ***p<0.001.";
footnote5 j=l "Program: t_14_2_1_arr.sas   Date: &sysdate9.";

/* Observed summary */
proc report data=obs_summ2 nowd headline headskip;
  column TRT01P N TOTAL_REL TOTAL_TAR OBS_ARR;
  define TRT01P   / display "Treatment Arm"        width=20;
  define N        / display "N"                    width=6  style=[just=c];
  define TOTAL_REL/ display "Confirmed Relapses"   width=12 style=[just=c];
  define TOTAL_TAR/ display "Person-Days at Risk"  width=16 style=[just=c] format=8.0;
  define OBS_ARR  / display "Observed ARR"         width=12 style=[just=c] format=6.3;
run;

/* Model results */
proc report data=arr_results nowd headline headskip;
  column Label RR PCTRED RR_LCL RR_UCL ProbChiSq;
  define Label    / display "Comparison"             width=25;
  define RR       / display "Rate Ratio"             width=10 style=[just=c] format=5.3;
  define PCTRED   / display "% Reduction"            width=12 style=[just=c] format=5.1;
  define RR_LCL   / display "95% CI Lower"           width=12 style=[just=c] format=5.3;
  define RR_UCL   / display "95% CI Upper"           width=12 style=[just=c] format=5.3;
  define ProbChiSq/ display "p-value"                width=10 style=[just=c] format=6.4;
run;

ods rtf close;
%put NOTE: t_14_2_1_arr.sas complete.;
