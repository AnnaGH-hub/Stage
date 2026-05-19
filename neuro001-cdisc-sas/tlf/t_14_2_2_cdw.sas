/*=============================================================================
  Program  : t_14_2_2_cdw.sas
  Output   : Table 14.2.2 — Confirmed Disability Worsening at 12 Weeks
  Model    : Cox proportional hazards (PROC PHREG)
  Population: Relapse-Evaluable (RELPOPFL='Y')
  Study    : NEURO-001 | Author: Anna Ghazaryan | Created: 2026-05-10
=============================================================================*/
%include "&root./macros/setup.sas";
%include "&root./macros/m_denom.sas";

%denom(ds=adam.adsl, flag=RELPOPFL, trtvar=TRT01PN, trtval=1, outmv=n_200);
%denom(ds=adam.adsl, flag=RELPOPFL, trtvar=TRT01PN, trtval=2, outmv=n_400);
%denom(ds=adam.adsl, flag=RELPOPFL, trtvar=TRT01PN, trtval=3, outmv=n_pbo);

/* ── Build time-to-event dataset from ADQS ── */
/* One record per subject: AVAL2=days to CDW or censoring, EVNTFL=Y/N      */
proc sort data=adam.adqs(where=(PARAMCD='EDSS' and RELPOPFL='Y'))
          out=edss_subj nodupkey;
  by USUBJID;
  /* Keep subject-level fields only */
run;

proc sql;
  create table tte_cdw as
  select distinct
    a.USUBJID,
    a.TRT01PN,
    a.TRT01P,
    a.TRTSDT,
    a.TRTEDT,
    a.RELPOPFL,
    a.BASEEDSC,
    a.PREDMT,
    /* CDW date from ADQS */
    q.CDWDT,
    /* Event flag */
    ifc(q.CDWDT ne ., 'Y', 'N') as EVNTFL length=1,
    /* Time to event or censoring (days from first dose) */
    case when q.CDWDT ne .
         then q.CDWDT - a.TRTSDT + 1
         /* Censored at last EDSS assessment date */
         else (select max(b.ADT) from adam.adqs b
               where b.USUBJID = a.USUBJID
                 and b.PARAMCD = 'EDSS'
                 and b.ANL01FL = 'Y') - a.TRTSDT + 1
    end as AVAL2
  from adam.adsl a
  left join (select USUBJID, max(CDWDT) as CDWDT format=yymmdd10.
             from adam.adqs
             where CDWFL='Y'
             group by USUBJID) q
    on a.USUBJID = q.USUBJID
  where a.RELPOPFL='Y';
quit;

/* ── Observed CDW proportions ── */
proc freq data=tte_cdw noprint;
  tables TRT01PN * EVNTFL / out=cdw_freq(keep=TRT01PN EVNTFL COUNT PERCENT);
run;

/* ── Cox proportional hazards model ── */
data tte_cox;
  set tte_cdw;
  PREDMT_N = ifc(PREDMT='Y', 1, 0);
  BEEDSS_N = ifc(BASEEDSC='4.0-5.5', 1, 0);
  EVNT_NUM = ifc(EVNTFL='Y', 1, 0);
run;

proc phreg data=tte_cox;
  class TRT01PN (ref='3') BASEEDSC (ref='<4.0') PREDMT (ref='N');
  model AVAL2 * EVNT_NUM(0) = TRT01PN BASEEDSC PREDMT / rl ties=efron;
  hazardratio 'NMX200 vs PBO' TRT01PN / at (TRT01PN=1 ref=3);
  hazardratio 'NMX400 vs PBO' TRT01PN / at (TRT01PN=2 ref=3);
  ods output HazardRatios=hr_output ParameterEstimates=cox_params;
run;

/* ── Kaplan-Meier event table (for figure) ── */
proc lifetest data=tte_cox outsurv=km_surv notable;
  time AVAL2 * EVNT_NUM(0);
  strata TRT01PN;
  ods output ProductLimitEstimates=km_table;
run;

/* ── Report ── */
ods rtf file="&outpath./t_14_2_2_cdw.rtf" style=journal bodytitle;

title1 j=c "Table 14.2.2";
title2 j=c "Confirmed Disability Worsening at 12 Weeks";
title3 j=c "Cox Proportional Hazards Model";
title4 j=c "Relapse-Evaluable Population — Study NEURO-001";

footnote1 j=l "CDW = increase in EDSS >=1.0 pt (>=0.5 if baseline EDSS >=5.5),";
footnote2 j=l "      confirmed at a visit >=12 weeks later.";
footnote3 j=l "Model: PROC PHREG. Covariates: treatment, baseline EDSS, prior DMT.";
footnote4 j=l "HR < 1 favours active treatment. CI = 95% confidence interval.";
footnote5 j=l "Program: t_14_2_2_cdw.sas   Date: &sysdate9.";

/* CDW proportion table */
proc report data=cdw_freq(where=(EVNTFL='Y')) nowd headline headskip;
  column TRT01PN COUNT PERCENT;
  define TRT01PN / display "Treatment (N)"  width=22 format=$20.;
  define COUNT   / display "Subjects with CDW (n)" width=22 style=[just=c];
  define PERCENT / display "(%)"            width=10 style=[just=c] format=5.1;
run;

/* Hazard ratio table */
proc report data=hr_output nowd headline headskip;
  column Description HazardRatio HRLowerCL HRUpperCL;
  define Description  / display "Comparison"      width=25;
  define HazardRatio  / display "Hazard Ratio"    width=14 style=[just=c] format=5.3;
  define HRLowerCL    / display "95% CI Lower"    width=13 style=[just=c] format=5.3;
  define HRUpperCL    / display "95% CI Upper"    width=13 style=[just=c] format=5.3;
run;

ods rtf close;
%put NOTE: t_14_2_2_cdw.sas complete.;
