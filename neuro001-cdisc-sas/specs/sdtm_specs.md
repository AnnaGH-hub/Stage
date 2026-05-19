# SDTM Mapping Specifications — NEURO-001

**Standard:** CDISC SDTM IG v3.3  
**MedDRA version:** 26.0  
**Controlled Terminology:** CDISC CT 2024-03  
**Author:** Anna Ghazaryan | Last updated: 2026-05-30

---

## General Rules

| Rule | Specification |
|------|---------------|
| STUDYID | `NEURO-001` (constant) |
| USUBJID | `NEURO-001-{SITEID}-{SUBJID}` via `CATX('-',...)` |
| Date format | ISO 8601: `YYMMDD10.` → `YYYY-MM-DD` |
| Partial dates | `YYYY-MM` or `YYYY` where day/month unknown |
| Study day | `QSSTDY = QS_DATE - RFSTDT + 1` |
| Missing dates | Stored as `''` (character) or `.` (numeric) — never imputed in SDTM |

---

## DM — Demographics

| SDTM Variable | Source | Derivation |
|---------------|--------|------------|
| STUDYID | Constant | `'NEURO-001'` |
| DOMAIN | Constant | `'DM'` |
| USUBJID | Demographics | `catx('-', STUDYID, SITEID, SUBJID)` |
| SUBJID | raw.SUBJID | Direct |
| SITEID | raw.SITEID | Direct |
| AGE | raw.DOB, raw.RFSTDT | `floor(intck('month',DOB,RFSTDT)/12 - (day(RFSTDT)<day(DOB))/12)` |
| AGEU | Constant | `'YEARS'` |
| SEX | raw.SEX_RAW | CT: M/F/UN |
| RACE | raw.RACE_RAW | CT: propcase mapping |
| ETHNIC | raw.ETHNIC_RAW | CT: propcase mapping |
| COUNTRY | raw.COUNTRY_RAW | ISO 3166-1 alpha-3, upcase |
| ARMCD | raw.ARM_CODE | Direct; `'SCRNFAIL'` for screen failures |
| ARM | raw.ARM_LABEL | Direct |
| RFSTDTC | raw.RFSTDT | `put(RFSTDT, yymmdd10.)` |
| RFENDTC | raw.RFENDT | `put(RFENDT, yymmdd10.)` |
| BRTHDTC | raw.DOB | `put(DOB, yymmdd10.)` |

---

## AE — Adverse Events

| SDTM Variable | Source | Derivation |
|---------------|--------|------------|
| AESEQ | Derived | Sequential within USUBJID via RETAIN |
| AETERM | raw.AE_VERBATIM | `propcase(strip(...))` |
| AEDECOD | raw.AE_PT | MedDRA v26.0 PT |
| AEHLT | raw.AE_HLT | MedDRA HLT |
| AEBODSYS | raw.AE_SOC | MedDRA SOC |
| AESEV | raw.CTCAE_GRADE | 1→MILD, 2→MODERATE, 3/4/5→SEVERE |
| AESER | raw.SERIOUS_FLAG | Y if serious, N otherwise |
| AEREL | raw.RELATEDNESS | RELATED / NOT RELATED / UNKNOWN |
| AEACN | raw.ACTION_TAKEN | propcase |
| AEOUT | raw.OUTCOME | CT: RECOVERED/RESOLVED etc. |
| AESTDTC | raw.AE_START | `put(AE_START, yymmdd10.)` |
| AEENDTC | raw.AE_END | `put(AE_END, yymmdd10.)` if not missing |
| TRTEMFL | Derived | `'Y'` if AE_START >= RFSTDT, else `'N'` |

### SUPP-AE Variables
| QNAM | QLABEL | Derivation |
|------|--------|------------|
| MSRELAPFL | MS Relapse Flag | `'Y'` if AEDECOD = 'Multiple Sclerosis Relapse' |
| IRCADJFL | IRC Adjudicated Confirmed Relapse | From raw.relapse_adjudication.IRC_CONFIRMED |

---

## QS — EDSS Scores

| SDTM Variable | Source | Derivation |
|---------------|--------|------------|
| QSTESTCD | Derived | EDSS / EDSSPY / EDSSCY / EDSSBS / EDSSSY / EDSSBB / EDSSVI / EDSSCB / EDSSOT |
| QSCAT | Constant | `'EDSS'` |
| QSSTRESN | raw FSS / EDSS_SCORE | Numeric result |
| QSSTRESC | Derived | `strip(put(QSSTRESN, best.))` |
| QSORRES | raw | Original reported value |
| VISITNUM | Derived | Distance-minimisation via `vwin_fmt` PROC FORMAT |
| QSBLFL | Derived | `'Y'` if VISITNUM=1 |
| QSSTDY | Derived | `QS_DATE - RFSTDT + 1` |

### Visit Window Format (`vwin_fmt`)

| Study Day Range | VISITNUM | Visit |
|-----------------|----------|-------|
| 1 – 14 | 1 | Baseline |
| 43 – 71 | 4 | Week 8 |
| 99 – 127 | 8 | Week 16 |
| 155 – 183 | 12 | Week 24 |
| 323 – 351 | 24 | Week 48 |
| 491 – 519 | 36 | Week 72 |
| 659 – 687 | 48 | Week 96 |
| Other | 99 | Unscheduled |

---

## MI — MRI Findings

| SDTM Variable | Source | Derivation |
|---------------|--------|------------|
| MITESTCD | Derived | MSGDCNT / MSLT2CNT / MSLT2VOL |
| MITEST | Derived | Full description per MITESTCD |
| MICAT | Constant | `'MRI'` |
| MISTRESN | raw | Numeric: 0 = zero lesions (NOT missing), `.` = scan missing |
| MISTRESC | raw | Character: `'0'` = zero lesions, `''` = scan missing |
| MIBLFL | Derived | `'Y'` if VISITNUM=1 |

> **CRITICAL:** A zero lesion count (scan performed, result = 0) must be stored as  
> `MISTRESN=0, MISTRESC='0'` — NOT as missing values.  
> Missing scan: `MISTRESN=., MISTRESC=''`.  
> Confusion between these two states invalidates the primary MRI analysis.
