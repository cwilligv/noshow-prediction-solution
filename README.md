# Predicting and preventing no-shows in workforce-training sessions

*A descriptive → predictive → prescriptive analytics proof of concept in R, built around one operational decision.*

*Prepared by Christian Willig · November 2026. Analysis designed and validated by the author; drafted with AI assistance.*

## The business

A **Chilean workforce-training company** prepares workers employed by its client companies (contractors in mining, construction and industrial services) for a mandatory **external competency assessment**.

- Before the exam, each worker attends a short online **preparation session** with a coach. Sessions are usually scheduled automatically for the day before the exam.
- The company bills its clients for each session delivered, using tiered prices in UF (*Unidad de Fomento*, Chile's inflation-indexed unit).

## The problem

Some workers don't show up to their session.

- **The company pays for it:** the coach hour is wasted, the slot is lost, and the session usually can't be billed.
- **The client pays for it too:** most of these workers sit the external exam a day or two later **without any preparation**, which is the outcome the client hired the company to prevent.

Operations already had a manual routine: a coordinator e-mails each worker and tries to confirm the session the day before. Nobody knew whether this effort was aimed at the right people, how much it was worth, or what else to do.

## The decision (we started here and worked backwards)

> **Every afternoon, what should the operations team do about tomorrow's sessions so fewer workers miss their preparation, without spending more on follow-up than the no-shows cost?**

| Levers (what the company controls) | Consequences (how people and the system react) | Results / KPIs |
|---|---|---|
| L1a automated reminder with a confirm/reschedule button | worker confirms, reschedules, or forgets | no-show rate |
| L1b escalate sessions still unconfirmed the evening before to the client's supervisor | supervisor makes sure the worker attends | lost revenue (CLP/yr) |
| L1c personal call from a coordinator | higher contact rate, about 10 minutes per call | wasted coach hours |
| L2 default time slot offered by the scheduler | attendance by time of day and work shifts | net value of the policy |
| L3 session timing relative to the exam | readiness and attendance | workers reaching the exam unprepared |
| L4 client terms (no-show fee, confirmation required) | client sends committed workers; risk to the relationship | client-level no-show rate |

**How the output is used:** at about 17:00, the scheduling dashboard lists tomorrow's unconfirmed sessions ranked by risk.
- Reminders and escalations go out automatically.
- Coordinators call only the small group above the call threshold.
- Each month, account managers receive no-show figures for each client.

## Results

### Descriptive: what happened
![trend](output/fig1_noshow_trend.png)

- **Last 12 months:** 751 sessions and **30 no-shows (4.0%)**, costing about **CLP 2.9M/yr**. In the 2025 peak year there were 240 no-shows, about **CLP 22.9M**.
- **A no-show costs about CLP 95k:** only **20%** of no-shows are rebooked within 60 days, so most of the session revenue is lost, plus the wasted coach hour.
- **About 80% of no-shows went to their exam 0–3 days later unprepared.**
- **One client accounts for 57% of the no-shows** in the last 12 months, and the top 3 clients for 80%.
- **Signals (2024+):**
  - Unconfirmed the day before although the e-mail was sent: **12.4%** no-shows, vs 3.5% when confirmed.
  - Worker missed a session before: **13.4%**, vs 4.9%.
  - Booked 8+ days ahead: **12–18%**, vs about 5%.

![confirmation](output/fig4_confirmation.png)

### Predictive: who will not show up
L1-regularised logistic regression (`glmnet`). Trained on Jan-2024 to Jun-2025, then tested **out of time** on the next 17 months (1,507 sessions, 76 no-shows).

| Model | Scored | Test AUC (95% CI) | Contact the riskiest 30% → no-shows reached |
|---|---|---|---|
| Random | – | 0.50 | 30% |
| At booking | at enrollment | 0.59 (0.52–0.65) | 37% |
| **Evening before** (+ confirmation status) | T-1, 17:00 | **0.645 (0.58–0.71)** | **51%** |

![gains](output/fig5_gains.png)

With only 4–5% no-shows, data recorded at enrollment says little. **Confirmation status the evening before is the signal that matters.**

### Prescriptive: what to do today
Act on a session when **risk × effect of the lever × CLP 95k > cost of the lever**. Errors cost different amounts depending on the lever:

| Lever | Cost of a false positive | Cost of a false negative | Act when risk ≥ | So… |
|---|---|---|---|---|
| Automated reminder | CLP 100 | CLP 14.3k | 0.7% | send to **everyone** |
| Escalate unconfirmed | CLP 600 | CLP 23.8k | 2.5% | escalate **all unconfirmed** (they average 6.6%) |
| Coordinator call | CLP 2,500 | CLP 33.3k | 7.5% | call **only** the reserved high-risk group (21.7% risk, about 1 call a week) |

![policy value](output/fig6_policy_value.png)

**Recommendation:**
- Automate reminders, escalate unconfirmed sessions, and reserve personal calls for the high-risk group. Together this should cut **about 30% of no-shows**: roughly CLP 0.5M/yr net now, and several million a year if volume returns to 2025 levels.
- Work with the top client on an attendance process before considering a no-show fee.
- **Don't** change the default slot: the slot effect seen in training doesn't hold in the later test period (4.8% vs 5.1%).
- **Don't** overbook: about 0.15 expected no-shows per slot-day.
- **Don't** move sessions further from the exam: 91% are already the day before.

The full write-up is in [`docs/executive_summary.md`](docs/executive_summary.md).

## Lessons worth sharing
- **Check for leakage before trusting results.** The first model looked far better than it should have. Records migrated from a legacy system had no time slot, and their no-shows had been loaded with no coach assigned, so "no coach" predicted a no-show almost perfectly. Modelling uses clean data from 2024 onward, and coach is excluded.
- **Prediction alone doesn't make a decision.** The models are modest (AUC 0.59–0.65), yet the analysis still answers what to do, because the decision rule weighs each lever's cost against the cost of a missed no-show.
- **Separate levers from predictors.** Confirmation is both a strong predictor and the lever being evaluated. Its historical association (adjusted odds ratio 0.32) is inflated by selection, because workers who answer the phone were going to attend anyway. So the effect of each lever is an explicit, stress-tested assumption, not a number read off the model.
- **At low volume an A/B test can't measure the effect.** About 60 sessions a month is too few, so the recommendation is cheap, low-risk levers plus monitoring before and after.

## Repository layout
```
R/noshow_analysis.R     full pipeline: descriptive, predictive, prescriptive, figures
data/sessions.csv       de-identified session-level dataset (13,816 sessions, 2021-2026)
data/README.md          data dictionary and de-identification notes
docs/executive_summary.md
output/                 figures (PNG), tables (CSV), results.txt
```

## How to run
```r
install.packages(c("dplyr", "ggplot2", "glmnet", "scales"))
```
```bash
Rscript R/noshow_analysis.R     # run from the repository root; writes to output/
```
The business assumptions are parameters at the top of the script:
- Coach cost per hour.
- Cost of each lever.
- Relative effect of each lever.

The sensitivity table `output/presc_sensitivity_calls.csv` shows how the call decision changes when these assumptions change.

*Built with R 4.2 · glmnet 4.1 · ggplot2.*
