/*=============================================================================
  Macro   : %exist
  Purpose : Return 1 if a dataset exists, 0 otherwise.
  Usage   : %if %exist(adam.adsl) %then ...;
  Author  : Anna Ghazaryan | NEURO-001
=============================================================================*/
%macro exist(ds);
  %sysfunc(exist(&ds.))
%mend exist;
