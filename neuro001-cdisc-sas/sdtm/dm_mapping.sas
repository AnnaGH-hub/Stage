/*=============================================================================
  Program  : dm_mapping.sas
  Domain   : DM — Demographics
  Standard : CDISC SDTM IG v3.3 | Special Purpose
  Study    : NEURO-001
  Author   : Anna Ghazaryan
  Created  : 2026-04-10
  Modified : 2026-05-15
  Input    : rawdata.demographics
  Output   : sdtm.dm
  Notes    : One record per subject. Screen failures included with
             ARMCD='SCRNFAIL'. All dates ISO 8601 (YYMMDD10.).
=============================================================================*/
%include "&root./macros/setup.sas";

/* ── Step 1: Read raw demographics ──────────────────────────────────────── */
data dm_raw;
  set rawdata.demographics;
run;

/* ── Step 2: Map to SDTM DM ─────────────────────────────────────────────── */
data sdtm.dm;
  set dm_raw;

  length STUDYID  $20   DOMAIN   $2    USUBJID  $40
         SUBJID   $20   SITEID   $10   RFSTDTC  $20
         RFENDTC  $20   BRTHDTC  $20   SEX      $1
         RACE     $200  ETHNIC   $200  COUNTRY  $3
         ARM      $200  ARMCD    $20   ACTARM   $200  ACTARMCD $20
         AGEU     $6    RFXSTDTC $20   RFXENDTC $20;

  STUDYID = 'NEURO-001';
  DOMAIN  = 'DM';

  /* Unique Subject Identifier: STUDYID-SITEID-SUBJID */
  USUBJID = catx('-', STUDYID, strip(SITEID), strip(SUBJID));

  /* Age: full years between DOB and reference start date                 */
  /* Correction: subtract 1 year if day-of-month not yet reached          */
  AGE  = floor( intck('month', DOB, RFSTDT) / 12
               - ( day(RFSTDT) < day(DOB) ) / 12 );
  AGEU = 'YEARS';

  /* ISO 8601 dates */
  RFSTDTC  = put(RFSTDT,  yymmdd10.);   /* reference start (first dose) */
  RFENDTC  = put(RFENDT,  yymmdd10.);   /* reference end   (last dose)  */
  BRTHDTC  = put(DOB,     yymmdd10.);   /* date of birth                */
  RFXSTDTC = RFSTDTC;                   /* first exposure date          */
  RFXENDTC = RFENDTC;                   /* last  exposure date          */

  /* Sex — CDISC controlled terminology */
  select (upcase(strip(SEX_RAW)));
    when ('M','MALE')    SEX = 'M';
    when ('F','FEMALE')  SEX = 'F';
    otherwise            SEX = 'UN';
  end;

  /* Race — CDISC CT: WHITE / BLACK OR AFRICAN AMERICAN /
                      ASIAN / AMERICAN INDIAN OR ALASKA NATIVE /
                      NATIVE HAWAIIAN OR OTHER PACIFIC ISLANDER /
                      MULTIPLE / UNKNOWN / NOT REPORTED             */
  RACE   = propcase(strip(RACE_RAW));

  /* Ethnicity — CDISC CT: HISPANIC OR LATINO / NOT HISPANIC OR LATINO */
  ETHNIC = propcase(strip(ETHNIC_RAW));

  /* Country — ISO 3166-1 alpha-3 */
  COUNTRY = upcase(strip(COUNTRY_RAW));

  /* Treatment arm */
  ARMCD    = strip(ARM_CODE);
  ARM      = strip(ARM_LABEL);
  ACTARMCD = strip(ACTARM_CODE);
  ACTARM   = strip(ACTARM_LABEL);

  /* Study day (for reference only) */
  RFSTDY = 1;

  keep STUDYID DOMAIN USUBJID SUBJID SITEID
       AGE AGEU SEX RACE ETHNIC COUNTRY
       ARM ARMCD ACTARM ACTARMCD
       RFSTDTC RFENDTC BRTHDTC RFXSTDTC RFXENDTC RFSTDY;
run;

/* ── Step 3: Sort ────────────────────────────────────────────────────────── */
proc sort data=sdtm.dm; by USUBJID; run;

/* ── Step 4: QC ──────────────────────────────────────────────────────────── */
%chk_req_vars(ds=sdtm.dm,
  varlist=STUDYID DOMAIN USUBJID SUBJID SITEID AGE AGEU SEX RACE ETHNIC
          COUNTRY ARM ARMCD RFSTDTC RFENDTC);

proc freq data=sdtm.dm;
  tables SEX RACE ETHNIC ARM COUNTRY / missing;
  title 'DM — QC: Categorical frequency check';
run;

proc means data=sdtm.dm n nmiss min mean max;
  var AGE;
  title 'DM — QC: Age distribution';
run;

%put NOTE: dm_mapping.sas complete. N=%nobs(sdtm.dm);
