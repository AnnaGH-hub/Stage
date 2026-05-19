/*=============================================================================
  Macro   : %denom
  Purpose : Compute population-level N denominator for a given flag variable.
            Stores result in a macro variable for use in TLF % calculations.
  Parameters:
    ds       = source dataset (default: adam.adsl)
    flag     = population flag variable (e.g., SAFFL, ITTFL)
    trtvar   = treatment variable (e.g., TRT01PN)
    trtval   = treatment value to filter on (numeric)
    outmv    = output macro variable name (default: _denom_n)
  Usage:
    %denom(flag=SAFFL, trtvar=TRT01PN, trtval=3, outmv=n_pbo);
    -- produces: &n_pbo = N for placebo in safety population
  Author  : Anna Ghazaryan | NEURO-001
=============================================================================*/

%macro denom(ds=adam.adsl, flag=SAFFL, trtvar=TRT01PN, trtval=, outmv=_denom_n);
  %global &outmv.;
  proc sql noprint;
    select count(*) into :&outmv. trimmed
    from &ds.
    where &flag. = 'Y'
    %if &trtval. ne %then %do;
      and &trtvar. = &trtval.
    %end;
    ;
  quit;
  %put NOTE: [%denom] &outmv. = &&&outmv. (flag=&flag., trt=&trtval.);
%mend denom;
