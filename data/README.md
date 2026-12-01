# `sessions.csv`: data dictionary

The file has one row per preparation session that ended with the worker **attending**, **not showing up** or **dropping out** (13,816 sessions, Jan-2021 to Nov-2026). Cancelled or client-suspended sessions are excluded.

## De-identification
- No names, national IDs (RUT), e-mails, phone numbers, free-text notes, or coach/staff identities.
- Client companies are replaced by pseudonyms (`C01` = largest client by session volume). The mapping is not kept anywhere in this repository.
- Exact dates are removed. Only the session **month** and **weekday** remain, and every date difference was calculated before export.
- Session ids were re-numbered after a random shuffle and can't be linked to the source system.
- A worker's history appears only as counts calculated in advance (prior sessions, any prior no-show). There is no worker identifier.

## Columns
| Column | Description |
|---|---|
| `session_id` | Sequential id (meaningless) |
| `client` | Pseudonymised client company |
| `session_month` | `YYYY-MM` of the session |
| `weekday` | Day of week of the session |
| `legacy_record` | 1 = record migrated from the legacy system (2021–2023, lower quality: slot unknown) |
| `outcome` | `attended` / `no_show` / `dropped_out` |
| `no_show` | Target: 1 if `outcome == "no_show"` |
| `lead_days` | Days between the enrollment request and the session |
| `exam_gap_days` | Days between the session and the worker's external exam (blank if unknown) |
| `slot` | Session time slot (`09h`, `12h`, `15h`, `18-20h`, …; `unknown` in legacy records) |
| `urgent_request` | 1 = enrollment flagged as urgent |
| `special_slot` | 1 = slot outside the standard schedule |
| `n_modules` | Number of assessment modules the worker is enrolled for (0–6) |
| `has_management_module`, `has_technical_module` | Flags for two specific modules |
| `role_group` | Job role grouped from free text (operator, supervisor, mechanic, …) |
| `group_size` | Workers the same client enrolled on the same day |
| `client_prior_sessions`, `client_prior_noshows` | Client's sessions and no-shows on earlier dates (no leakage) |
| `worker_prior_sessions` | Worker's earlier sessions (capped at 3) |
| `worker_prior_noshow` | 1 = worker missed an earlier session |
| `rescheduled` | 1 = session date changed before the session day |
| `confirmed_before_day` | 1 = a coordinator marked the session as confirmed before the session day |
| `email_before_day` | 1 = a scheduling e-mail was logged before the session day (log starts Feb-2025) |
| `rebooked_60d` | For no-shows only: 1 = the worker attended another session within 60 days |
| `slot_day_sessions` | Sessions in the same slot on the same day (used for the overbooking check) |
