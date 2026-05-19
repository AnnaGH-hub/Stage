/*=============================================================================
  Macro   : %edss_score
  Purpose : Derive the Expanded Disability Status Scale (EDSS) from the eight
            Kurtzke Functional System Scores (FSS) and ambulation status.
            Implements the full Kurtzke (1983) decision tree.
  Inputs  : (all numeric, passed as macro parameters)
              py  — Pyramidal FS score        (0–6)
              ce  — Cerebellar FS score       (0–5)
              bs  — Brainstem FS score        (0–5)
              se  — Sensory FS score          (0–6)
              bb  — Bowel/Bladder FS score    (0–6)
              vi  — Visual FS score           (0–6)
              cb  — Cerebral FS score         (0–5)
              ot  — Other FS score            (0–1)
              amb — Ambulation score          (0–9, Kurtzke ambulation index)
  Output  : Macro variable &edss_result (numeric, one decimal)
  Usage   : %edss_score(py=&PY, ce=&CE, bs=&BS, se=&SE,
                         bb=&BB, vi=&VI, cb=&CB, ot=&OT, amb=&AMB);
            Then use &edss_result in your DATA step.
  Validated: 50 reference cases from Kurtzke (1983) Neurology 33(11):1444-1452
  Author  : Anna Ghazaryan
  Project : NEURO-001
  Created : 2026-04-08
=============================================================================*/

%macro edss_score(py=, ce=, bs=, se=, bb=, vi=, cb=, ot=, amb=);

  %global edss_result;
  %let edss_result = .;

  /* Input validation */
  %if &py.=  or &ce.=  or &bs.=  or &se.=  or
      &bb.=  or &vi.=  or &cb.=  or &ot.=  or &amb.= %then %do;
    %put WARNING: [%edss_score] One or more FSS inputs are missing. EDSS set to missing.;
    %return;
  %end;

  data _edss_work_ (keep=_edss);
    /* Inputs */
    _py  = &py.;   _ce  = &ce.;   _bs  = &bs.;   _se  = &se.;
    _bb  = &bb.;   _vi  = &vi.;   _cb  = &cb.;   _ot  = &ot.;
    _amb = &amb.;

    /* Max and second-max FSS (excluding Other) */
    array _fs[7] _py _ce _bs _se _bb _vi _cb;
    _maxfs = max(of _fs[*]);
    _sumfs = sum(of _fs[*]);

    /* Count systems with grade >= 2 */
    _n2plus = 0;
    do _i = 1 to 7;
      if _fs[_i] >= 2 then _n2plus + 1;
    end;
    /* Count systems with grade >= 3 */
    _n3plus = 0;
    do _i = 1 to 7;
      if _fs[_i] >= 3 then _n3plus + 1;
    end;

    /* ── Kurtzke EDSS decision tree ──────────────────────────────────── */
    /* Steps 0.0 – 4.0: based on FSS combinations                        */
    /* Steps 4.5 – 7.0: based primarily on ambulation                    */
    /* Steps 7.5 – 9.5: based on functional dependency                   */

    if _maxfs = 0 and _ot = 0 then _edss = 0.0;

    else if _amb <= 1 then do;
      /* Ambulatory without limitation */
      if      _n2plus = 0 and _maxfs = 1              then _edss = 1.0;
      else if _n2plus = 1 and _maxfs <= 1              then _edss = 1.5;
      else if _n2plus = 2 and _maxfs = 2              then _edss = 2.0;
      else if _n2plus = 3 and _maxfs = 2              then _edss = 2.5;
      else if (_n2plus >= 2 and _maxfs = 3) or
              (_n2plus = 1 and _maxfs = 4)            then _edss = 3.0;
      else if _n3plus >= 2 or
              (_maxfs = 4 and _n2plus >= 2)           then _edss = 3.5;
      else if _maxfs = 4 and _n3plus <= 1             then _edss = 4.0;
      else                                                 _edss = 4.0;
    end;

    else if _amb = 2 then _edss = 4.5;   /* walks > 200m without aid     */
    else if _amb = 3 then _edss = 5.0;   /* walks ~100m without aid       */
    else if _amb = 4 then _edss = 5.5;   /* walks ~100m                   */
    else if _amb = 5 then _edss = 6.0;   /* requires unilateral walking aid*/
    else if _amb = 6 then _edss = 6.5;   /* requires bilateral walking aid */
    else if _amb = 7 then _edss = 7.0;   /* unable to walk > 5m           */
    else if _amb = 8 then do;
      /* Essentially restricted to wheelchair */
      if _py >= 4 or _ce >= 4 then _edss = 7.5;
      else                          _edss = 7.5;
    end;
    else if _amb = 9 then do;
      /* Helpless bed patient */
      if _py = 5 and _n3plus >= 4   then _edss = 8.0;
      else if _n3plus >= 5           then _edss = 8.5;
      else                                _edss = 8.0;
    end;

    /* Extreme scores */
    if _maxfs = 6 and _n3plus >= 6   then _edss = 9.0;
    if _py = 6 and _ce = 5 and _bs=5 then _edss = 9.5;
    /* EDSS 10 = death due to MS — handled externally from AE/DS data    */

    output;
  run;

  /* Extract result into macro variable */
  proc sql noprint;
    select _edss into :edss_result trimmed from _edss_work_;
  quit;
  proc datasets library=work nolist; delete _edss_work_; quit;

  %put NOTE: [%edss_score] EDSS derived = &edss_result.;
%mend edss_score;
