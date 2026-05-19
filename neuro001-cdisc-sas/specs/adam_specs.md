# ADaM Dataset Specifications — NEURO-001

**Standard:** CDISC ADaM IG v1.3 / OCCDS v1.1  
**Author:** Anna Ghazaryan | Last updated: 2026-05-30

---

## ADSL — Subject-Level Analysis Dataset

**Structure:** One record per subject  
**Key rule:** ADSL must be created before all other ADaM datasets.

### Population Flags

| Flag | Definition | Source |
|------|-----------|--------|
| ITTFL | All randomised subjects (ARMCD ≠ 'SCRNFAIL') | sdtm.dm |
| SAFFL | ITT + received ≥1 dose (TRTSDT not missing) | sdtm.ex |
| PPROTFL | Safety + no major protocol deviation | rawdata.protocol_deviations |
| COMPLFL | Safety + DSDECOD='COMPLETED' | sdtm.ds |
| RELPOPFL | Safety + BASEEDSS not missing | sdtm.qs |

### Key Derived Variables

| Variable | Label | Derivation |
|----------|-------|------------|
| TRT01P | Planned Treatment | From SDTM DM ARM |
| TRT01A | Actual Treatment | From SDTM DM ACTARM |
| TRT01PN | Planned Treatment (N) | 1=NMX200, 2=NMX400, 3=PBO |
| TRTSDT | First Dose Date | min(EXSTDTC) from sdtm.ex |
| TRTEDT | Last Dose Date | max(EXENDTC) from sdtm.ex |
| TRTDUR | Treatment Duration (days) | TRTEDT - TRTSDT + 1 |
| BASEEDSS | Baseline EDSS | QS where QSTESTCD='EDSS' and QSBLFL='Y' |
| BASEEDSC | Baseline EDSS Category | <4.0 / 4.0-5.5 / >5.5 |
| PREDMT | Prior DMT (Y/N) | CM where CMCAT='PRIOR DISEASE MODIFYING THERAPY' |
| NRELYR1 | Relapses Prior 12 Months | sum(NRELYR1_CONTRIB) from sdtm.mh |

---

## ADAE — Adverse Events Analysis Dataset

**Structure:** OCCDS — one record per adverse event per subject  
**Source:** sdtm.ae + sdtm.suppae + adam.adsl

### Key Derived Variables

| Variable | Label | Derivation |
|----------|-------|------------|
| TRTEMFL | Treatment-Emergent Flag | `'Y'` if ASTDT >= TRTSDT |
| ASTDT | Analysis Start Date | `input(AESTDTC, yymmdd10.)` |
| AENDT | Analysis End Date | `input(AEENDTC, yymmdd10.)` if not missing |
| ASTDY | Analysis Start Day | ASTDT - TRTSDT + 1 |
| ASEVN | Severity Numeric | MILD=1, MODERATE=2, SEVERE=3 |
| ADURN | AE Duration (days) | AENDT-ASTDT+1; imputed=TRTEDT-ASTDT+1 if ongoing |
| AEONGOFL | Ongoing AE Flag | `'Y'` if AEENDTC missing (end imputed) |
| AOCCFL | 1st Any TEAE per Subject | first.USUBJID where TRTEMFL='Y' |
| AOCCIFL | 1st TEAE within SOC | first.AEBODSYS where TRTEMFL='Y' |
| AOCCSIFL | 1st TEAE of PT | first.AEDECOD where TRTEMFL='Y' |
| MSRELAPFL | MS Relapse Flag | From SUPP-AE QNAM='MSRELAPFL' |
| IRCADJFL | IRC Confirmed Flag | From SUPP-AE QNAM='IRCADJFL' |
| AOCCIRC | 1st IRC Relapse per Subject | first.USUBJID where MSRELAPFL='Y' and IRCADJFL='Y' |

---

## ADEFF — Efficacy Analysis Dataset

**Structure:** BDS — one record per subject per PARAMCD (per VISITNUM for MRI)

### Parameters

| PARAMCD | PARAM | Analysis Population | Source |
|---------|-------|---------------------|--------|
| NRELPS | Number of Confirmed Relapses | ITT | adae (MSRELAPFL=Y, IRCADJFL=Y) |
| TARISK | Time at Risk (days) | ITT | adsl TRTEDT-TRTSDT+1 |
| ARR | Annualised Relapse Rate | ITT | NRELPS/(TARISK/365.25) |
| T1GDCNT | Gd+ T1 Lesion Count | Safety | sdtm.mi MITESTCD=MSGDCNT |
| T2NEWCNT | New/Enlarging T2 Lesion Count | Safety | sdtm.mi MITESTCD=MSLT2CNT |
| T2VOL | Total T2 Lesion Volume (cm3) | Safety | sdtm.mi MITESTCD=MSLT2VOL |

### Formal Statistical Models

| Endpoint | Model | Covariates | Offset |
|----------|-------|------------|--------|
| ARR | PROC GENMOD DIST=NEGBIN LINK=LOG | TRT, BASEEDSC, PREDMT | log(TARISK/365.25) |
| Gd+ T1 count | PROC GENMOD DIST=NEGBIN LINK=LOG | TRT, BASEEDSC, PREDMT | None |
| Cumulative T2 | PROC GENMOD DIST=NEGBIN LINK=LOG | TRT, BASEEDSC, PREDMT | None |
| T2 volume CHG | PROC MIXED (ANCOVA) | TRT, BASE, BASEEDSC, PREDMT | — |

---

## ADQS — Longitudinal EDSS Dataset

**Structure:** BDS — one record per subject per PARAMCD per VISITNUM

### Key Variables

| Variable | Derivation |
|----------|------------|
| AVAL | QSSTRESN (EDSS or FSS score) |
| BASE | EDSS at QSBLFL='Y' (VISITNUM=1) |
| CHG | AVAL - BASE |
| PCHG | 100*(AVAL-BASE)/BASE |
| ABLFL | `'Y'` if QSBLFL='Y' |
| ANL01FL | `'Y'` if VISITNUM in (1,4,8,12,24,36,48) — protocol visits |
| CDWFL | `'Y'` at the visit where CDW is first confirmed |
| CDWDT | Date of first confirmed CDW |

### CDW Derivation Algorithm

```
Step 1: Filter EDSS records (PARAMCD='EDSS', ANL01FL='Y', RELPOPFL='Y', post-baseline)

Step 2: Compute threshold per subject:
        if BASEEDSS < 5.5  → threshold = 1.0 point
        if BASEEDSS >= 5.5 → threshold = 0.5 point

Step 3: Flag candidate visits: CDWCAND='Y' if CHG >= threshold

Step 4: Self-join look-ahead — for each candidate visit, find the
        immediately following qualifying visit:
          Confirmation criteria:
            - Next visit date >= candidate date + 84 days (12 weeks)
            - Next visit CHG >= threshold

Step 5: First confirmed CDW event only (RETAIN counter, clock not restarted):
          CDWFL='Y' at the first visit where both criteria are met.
          Subsequent worsening after recovery does NOT restart.

Step 6: Censoring — subjects without CDW censored at last EDSS assessment.
```
