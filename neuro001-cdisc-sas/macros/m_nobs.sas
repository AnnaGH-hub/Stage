/*=============================================================================
  Macro   : %nobs
  Purpose : Return the number of observations in a SAS dataset.
  Usage   : %let n = %nobs(adam.adsl);
  Author  : Anna Ghazaryan | NEURO-001
=============================================================================*/
%macro nobs(ds);
  %local dsid n;
  %let dsid = %sysfunc(open(&ds.));
  %if &dsid = 0 %then %do;
    %put WARNING: [%nobs] Cannot open &ds.;
    0
  %end;
  %else %do;
    %let n = %sysfunc(attrn(&dsid., nlobs));
    %let dsid = %sysfunc(close(&dsid.));
    &n.
  %end;
%mend nobs;
