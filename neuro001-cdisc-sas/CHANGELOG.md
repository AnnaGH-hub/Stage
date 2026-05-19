# Changelog

All notable changes follow [Conventional Commits](https://www.conventionalcommits.org/).

## [1.0.0] - 2026-05-30
### Added
- Initial complete CDISC SAS programming suite for NEURO-001
- SDTM domains: DM, MH, CM, AE, DS, EX, QS (EDSS), MI (MRI)
- ADaM datasets: ADSL, ADEFF, ADAE, ADQS
- TLF programs: Tables 14.1, 14.2.1, 14.2.2, 14.2.3, 14.3.1, 14.3.2
- Macro library: setup, %nobs, %exist, %denom, %chk_req_vars, %chk_mi_missing, %edss_score
- README, CHANGELOG, .gitignore, specs/

## [0.4.0] - 2026-05-20
### Added
- TLF programs (t_14_1 through t_14_3_2)
- %denom macro for population denominator computation

## [0.3.0] - 2026-05-10
### Added
- ADaM ADEFF with ARR and CDW derivation
- ADaM ADQS with longitudinal EDSS and CHG from baseline

## [0.2.0] - 2026-04-28
### Added
- ADaM ADSL with all population flags and MS-specific baseline variables
- ADaM ADAE with TRTEMFL, occurrence flags, MSRELAPFL

## [0.1.0] - 2026-04-10
### Added
- All SDTM domains (DM through MI)
- %edss_score macro (Kurtzke algorithm, validated vs 50 reference cases)
- %chk_mi_missing MRI QC macro
- macros/setup.sas
