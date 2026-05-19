/*=============================================================================
  Program : setup.sas
  Purpose : Global library assignments, paths, options and utility macros.
            %include this at the top of every program in this project.
  Author  : Anna Ghazaryan
  Project : NEURO-001 — CDISC SAS Programming Suite
  Created : 2026-03-15
  Modified: 2026-05-30
=============================================================================*/

/* ── 1. Global SAS options ─────────────────────────────────────────────── */
options
  mprint          /* expand macro calls in log                  */
  mlogic          /* trace macro logic (%if, %do) in log        */
  symbolgen       /* show macro variable resolutions in log     */
  nodate          /* suppress date in output                    */
  nonumber        /* suppress page numbers in PROC output       */
  ls   = 200      /* line size                                  */
  ps   = 9999     /* page size (effectively suppress page breaks)*/
  fmtsearch = (work library)
;

/* ── 2. Project root — EDIT THIS LINE for your environment ─────────────── */
%let root     = /projects/neuro001;
%let outpath  = &root./output;
%let specpath = &root./specs;

/* ── 3. Library assignments ────────────────────────────────────────────── */
libname rawdata  "&root./data/raw"   access = readonly;
libname sdtm     "&root./data/sdtm";
libname adam     "&root./data/adam";
libname tflout   "&root./output";

/* ── 4. MedDRA and controlled terminology formats ──────────────────────── */
/* (In a real project these would reference a central format catalogue)     */
libname fmtlib   "&root./data/formats";
options fmtsearch = (fmtlib work library);

/* ── 5. Utility macros ─────────────────────────────────────────────────── */

/* %nobs(ds) — return number of observations in a dataset */
%macro nobs(ds);
  %local dsid n;
  %let dsid = %sysfunc(open(&ds));
  %if &dsid = 0 %then %do;
    %put WARNING: [%nobs] Cannot open dataset &ds;
    0
  %end;
  %else %do;
    %let n = %sysfunc(attrn(&dsid, nlobs));
    %let dsid = %sysfunc(close(&dsid));
    &n
  %end;
%mend nobs;

/* %exist(ds) — return 1 if dataset exists, 0 otherwise */
%macro exist(ds);
  %sysfunc(exist(&ds))
%mend exist;

/* ── 6. Log banner ─────────────────────────────────────────────────────── */
%put NOTE: =================================================================;
%put NOTE: NEURO-001 CDISC SAS Project — setup.sas loaded;
%put NOTE: Root    : &root.;
%put NOTE: Output  : &outpath.;
%put NOTE: SAS     : &sysvlong.;
%put NOTE: Date    : &sysdate9.  Time: &systime.;
%put NOTE: =================================================================;
