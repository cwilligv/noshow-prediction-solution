# Preparation-session no-shows: executive summary

*Prepared by Christian Willig · November 2026. Analysis designed and validated by the author; drafted with AI assistance.*

*Company: a Chilean workforce-training provider that prepares client companies' workers for an external competency assessment.*
*Data: 6,823 sessions from Jan-2024 to Nov-2026. 2021–2023 legacy records are used only for the trend.*
*Code: `R/noshow_analysis.R`. Numbers: `output/results.txt`.*

---

## 1. The decision

> **Every afternoon, what should we do about tomorrow's sessions so fewer workers miss their preparation, without spending more on follow-up than the no-shows cost?**

This decision comes up every day, with three options for each session:
1. Standard e-mail only.
2. Automated reminder, or escalation to the client's supervisor.
3. Personal call from a coordinator.

On top of that come a few policies: the default time slot, the timing relative to the exam, and the terms agreed with clients.

| Levers | Consequences | KPIs |
|---|---|---|
| L1a automated reminder (confirm/reschedule button), 24–48h before | worker remembers, confirms or frees the slot early | no-show rate |
| L1b escalate sessions unconfirmed at 17:00 the day before to the client's supervisor | supervisor makes sure the worker attends | lost revenue (CLP/yr) |
| L1c personal coordinator call | higher contact rate, about 10 minutes per call | wasted coach hours |
| L2 default slot offered by the scheduler (first free one: 9am → 12pm → 3pm → 6pm) | attendance by time of day, constrained by shifts | net value = losses avoided − cost |
| L3 session timing vs. the exam | readiness and attendance | share of workers reaching the exam unprepared |
| L4 client terms (no-show fee, confirmation required) | more committed workers vs. relationship risk | client no-show rate, retention |

**How the output is used:**
- At 17:00, the scheduling dashboard lists tomorrow's unconfirmed sessions ranked by risk.
- The system sends the reminders and escalations.
- Coordinators call only the sessions above the call threshold.
- Each month, account managers receive no-show figures for each client.

## 2. Descriptive: what happened
- **Size of the problem:** in the last 12 months there were 751 sessions and **30 no-shows (4.0%), about CLP 2.9M/yr**, roughly 4–5% of session revenue. The 2025 peak year had 240 no-shows (**CLP 22.9M**), so the problem grows with volume.
- **Cost of one no-show is about CLP 95k:**
  - Revenue per session is CLP 87.8k.
  - Only 20% of no-shows are rebooked within 60 days, so most of that revenue is lost.
  - Add an assumed CLP 25k for the coach's hour.
- **Hidden cost to the client:** **about 80% of no-shows sat their exam 0–3 days later unprepared.**
- **Concentration:** one client (C06) accounts for **57%** of no-shows, and the top 3 for 80%.
- **Signals:**

| Signal (2024+) | No-show rate |
|---|---|
| E-mail sent but **not confirmed** before session day | **12.4%** (vs 3.5% confirmed) |
| Worker missed a session before | **13.4%** (vs 4.9%) |
| Booked 8+ days ahead | **12–18%** (vs about 5%) |
| Friday / Saturday | 8.8% / 10.4% |
| Evening vs 9am slot | 6.9% vs 4.1% in training, **not confirmed in the test period** (4.8% vs 5.1%) |

The existing manual confirmation works: confirmed sessions rarely fail. **The risk sits in the sessions nobody managed to confirm.**

## 3. Predictive: anticipating no-shows
Two L1-regularised logistic models were trained on Jan-2024 to Jun-2025 and tested on the next 17 months (1,507 sessions, 76 no-shows):

| Model | Test AUC (95% CI) | Contact the riskiest 30% → reach |
|---|---|---|
| Random | 0.50 | 30% of no-shows |
| At booking | 0.59 (0.52–0.65) | 37% |
| **Evening before (+ confirmation status)** | **0.645 (0.58–0.71)** | **51%** |

**For the business:** with no-shows at 4–5%, data captured at enrollment says little. Confirmation status is the signal that matters, and the model adds a useful ranking on top of it. It isn't strong enough to justify a broad call programme.

## 4. Prescriptive: the action to take today
Act when **risk × effect × CLP 95k > cost of acting**. The two kinds of error cost different amounts:

| Lever | False positive (acting on someone who would have come) | False negative (a no-show we could have prevented) | Act when risk ≥ | Rule |
|---|---|---|---|---|
| Automated reminder (CLP 100, −15%) | CLP 100 | CLP 14.3k | 0.7% | **everyone** |
| Escalate unconfirmed (CLP 600, −25%) | CLP 600 | CLP 23.8k | 2.5% | **all unconfirmed** at 17:00 T-1 (they average 6.6%) |
| Coordinator call (CLP 2,500, −35%) | CLP 2,500 | CLP 33.3k | 7.5% | **only** unconfirmed sessions where the worker missed before or was booked ≥ 8 days ahead (21.7% risk, about 1 call a week) |

| Policy (test-period outcomes) | Net/yr at current volume | At 2025 volume |
|---|---|---|
| Automated reminder to all | **+CLP 0.47M** | **+CLP 2.3M** |
| Escalate unconfirmed at T-1 | **+CLP 0.40M** | **+CLP 2.0M** |
| Call the reserved high-risk group | **+CLP 0.14M** | **+CLP 0.7M** |
| Call the top 30% by at-booking risk | −CLP 0.10M | −CLP 0.48M |
| Call every unconfirmed session | −CLP 0.12M | −CLP 0.61M |
| Call everyone | −CLP 0.62M | −CLP 3.1M |

Sensitivity: a broad call programme only pays off if a call cuts risk by ≥ 50% *and* costs ≤ CLP 1,500.

### Recommendation
1. **Do now:**
   - Automated reminder with a confirm/reschedule button.
   - Automatic escalation of sessions unconfirmed at 17:00 T-1.
   - Expected effect is **about −30% no-shows**: roughly CLP 0.5M/yr net today and several million a year at peak volume.
2. **Keep coordinator calls for the reserved high-risk group only.**
3. **Hold an attendance review with client C06**, which accounts for more than half of the no-shows. Agree a "confirmation required" clause for repeat offenders. A 50% no-show fee (about CLP 1.3M/yr if behaviour stays the same) is a negotiating fallback only.
4. **Don't pursue:**
   - Changing the default slot, because the effect doesn't hold out of time.
   - Moving sessions further from the exam, because 91% are already the day before.
   - Overbooking, because there are about 0.15 expected no-shows per slot-day.

### KPIs to track monthly
- No-show rate.
- Share of sessions confirmed by T-1 17:00 (target > 80%).
- Share of no-shows rebooked before the exam (today 20%).
- No-show cost in CLP.
- No-show rate of the top client.

## 5. Caveats and next steps
- **Assumptions to replace** with real figures (parameters at the top of the script):
  - Coach hour: CLP 25k.
  - Cost of each lever.
  - Effect of each lever.
- **Why not an A/B test:** the historical association of confirmation with attendance (adjusted odds ratio 0.32) is inflated by selection. At about 60 sessions a month, an A/B test can't measure a 25% effect. Roll out the cheap levers instead, compare before and after for 6 months, and re-run the script quarterly.
- **Data to start capturing:**
  - Each contact attempt: channel, time and result.
  - A structured no-show reason.
  - A confirmation timestamp when the worker clicks.
- **Productionise:** a nightly job writes the T-1 risk score to the scheduling system.
- **Data quality:** legacy records from 2021–23 (unknown slot, no-shows loaded with no coach) were excluded from modelling. Coach performance was not assessed, because it is confounded with slot and period.
