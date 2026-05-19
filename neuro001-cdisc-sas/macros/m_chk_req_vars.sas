/*=============================================================================
  Macro   : %chk_req_vars
  Purpose : Verify that all required CDISC variables exist in a dataset.
            Writes ERROR to log for any missing variable.
  Parameters:
    ds      = dataset to check  (e.g., sdtm.ae)
    varlist = space-separated list of required variable names
  Usage:
    %chk_req_vars(ds=sdtm.dm,
                  varlist=STUDYID DOMAIN USUBJID SUBJID AGE AGEU SEX);
  Author  : Anna Ghazaryan | NEURO-001
=============================================================================*/
%macro chk_req_vars(ds=, varlist=);
  %local i var dsid rc;
  %let dsid = %sysfunc(open(&ds.));
  %if &dsid = 0 %then %do;
    %put ERROR: [%chk_req_vars] Cannot open dataset &ds.;
    %return;
  %end;

  %let i = 1;
  %do %while (%scan(&varlist., &i., %str( )) ne %str());
    %let var = %scan(&varlist., &i., %str( ));
    %if %sysfunc(varnum(&dsid., &var.)) = 0 %then
      %put ERROR: [%chk_req_vars] Required variable &var. MISSING from &ds.;
    %else
      %put NOTE:  [%chk_req_vars] &var. — OK;
    %let i = %eval(&i. + 1);
  %end;

  %let dsid = %sysfunc(close(&dsid.));
%mend chk_req_vars;
