/*=============================================================================
  Macro   : %chk_mi_missing
  Purpose : Quality-control check for the MI (MRI) SDTM domain.
            Distinguishes between:
              - MISTRESN = 0  : scan performed, zero lesions found (valid)
              - MISTRESN = .  : scan not performed or result unavailable
            Produces a reconciliation log dataset and prints a summary.
  Parameters:
    ds       = MI domain dataset     (default: sdtm.mi)
    out      = output discrepancy log (default: work.mi_qc_log)
    testcds  = space-separated MITESTCD values to check
               (default: MSGDCNT MSLT2CNT MSLT2VOL)
  Usage:
    %chk_mi_missing(ds=sdtm.mi, out=work.mi_qc_log);
  Author  : Anna Ghazaryan | NEURO-001
=============================================================================*/
%macro chk_mi_missing(ds=sdtm.mi, out=work.mi_qc_log,
                       testcds=MSGDCNT MSLT2CNT MSLT2VOL);

  /* ── Step 1: isolate records for specified test codes ── */
  data _mi_chk_;
    set &ds.;
    where MITESTCD in (
      %let i=1;
      %do %while(%scan(&testcds.,&i.,%str( )) ne %str());
        "%scan(&testcds.,&i.,%str( ))"
        %let i=%eval(&i.+1);
      %end;
    );
  run;

  /* ── Step 2: flag zero vs missing ── */
  data &out.;
    set _mi_chk_;
    length QCFLAG $20 QCMSG $200;
    if      MISTRESN = 0 and strip(MISTRESC) = '0' then do;
      QCFLAG = 'ZERO_LESIONS';
      QCMSG  = 'Scan performed — zero lesions confirmed.';
    end;
    else if MISTRESN = . and strip(MISTRESC) = ''  then do;
      QCFLAG = 'MISSING_SCAN';
      QCMSG  = 'WARNING: Scan result missing — verify with imaging CRO.';
    end;
    else if MISTRESN = . and strip(MISTRESC) ne '' then do;
      QCFLAG = 'INCONSISTENT';
      QCMSG  = 'ERROR: MISTRESN missing but MISTRESC populated — investigate.';
    end;
    else do;
      QCFLAG = 'VALID';
      QCMSG  = 'Numeric result present.';
    end;
  run;

  /* ── Step 3: summary to log ── */
  proc freq data=&out. noprint;
    tables MITESTCD * VISITNUM * QCFLAG / out=_mi_summ_ (keep=MITESTCD VISITNUM QCFLAG COUNT);
  run;

  proc print data=_mi_summ_ noobs label;
    title "[%chk_mi_missing] MRI Data QC Summary — &ds.";
    label MITESTCD="Test Code" VISITNUM="Visit" QCFLAG="Status" COUNT="N";
  run;

  /* ── Step 4: ERROR check — write to log ── */
  data _null_;
    set &out.;
    where QCFLAG in ('MISSING_SCAN','INCONSISTENT');
    put "WARNING: [chk_mi_missing] " USUBJID= VISITNUM= MITESTCD= QCFLAG= QCMSG=;
  run;

  proc datasets library=work nolist;
    delete _mi_chk_ _mi_summ_;
  quit;

  %put NOTE: [%chk_mi_missing] QC complete. Log in &out. — obs=%nobs(&out.);
%mend chk_mi_missing;
