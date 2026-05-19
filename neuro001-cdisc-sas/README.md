# NEURO-001 — CDISC SAS Programming Project

**Author:** Anna Ghazaryan  
**Internship:** Gurus LLC, Yerevan, Armenia — March–May 2026  
**University:** UFAR × Université de Toulouse  
**Degree:** Licence en Informatique (L3) — Personal Applied Project

---

## Overview

Complete, submission-quality CDISC SAS programming suite for **NEURO-001** — a fictionalised Phase II/III double-blind, placebo-controlled trial of **NeuroMod-X**, a novel oral DMT for Relapsing-Remitting Multiple Sclerosis (RRMS).

```
Raw CRF Data → SDTM Domains → ADaM Datasets → TLF Outputs
```

**Study design:** 480 RRMS patients randomised 1:1:1 to NeuroMod-X 200mg / 400mg / Placebo, 96 weeks, 42 sites.  
**Primary endpoint:** Annualised Relapse Rate (ARR) at Week 96.

---

## Standards

| Standard | Version |
|----------|---------|
| CDISC SDTM IG | v3.3 |
| CDISC ADaM IG | v1.3 |
| ADaM OCCDS | v1.1 |
| MedDRA | v26.0 |
| ICH E3 / E9(R1) | — |

---

## Repository Structure

```
neuro001-cdisc-sas/
├── macros/            setup, utility macros, EDSS algorithm
├── sdtm/              DM MH CM AE DS EX QS MI
├── adam/              ADSL ADEFF ADAE ADQS
├── tlf/               6 tables (14.1, 14.2.1-3, 14.3.1-2)
├── specs/             mapping specifications
└── data/              gitignored — never commit patient data
```

## Execution Order

```
macros/setup.sas  →  sdtm/ (dm→mh→cm→ds→ex→ae→qs→mi)
→  adam/ (adsl→adae→adeff→adqs)  →  tlf/ (14.1→14.2→14.3)
```

## Setup

```bash
git clone https://github.com/YOUR_USERNAME/neuro001-cdisc-sas.git
# Edit macros/setup.sas: set %let root = /your/path;
# Place raw data in data/raw/
# Run programs in order above
```

---

*All data are entirely fictionalised. No real patient data included.*  
*Built during training internship at [Gurus LLC](https://gurus.am) — Armenia's leading clinical biometrics company.*
