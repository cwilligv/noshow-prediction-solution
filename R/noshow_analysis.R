# =============================================================================
# Preparation-session no-shows: descriptive -> predictive -> prescriptive
# Prepared by Christian Willig - November 2026
# -----------------------------------------------------------------------------
# DECISION: every afternoon, what should the operations team do about tomorrow's
# sessions (standard e-mail / automated reminder / escalate to the client's
# requester / personal call) so fewer workers miss their preparation, without
# spending more on follow-up than no-shows cost?
#
# LEVERS                           CONSEQUENCES                        KPIs
#  L1a automated reminder           worker confirms / reschedules       no-show rate
#  L1b escalate unconfirmed (T-1)   supervisor makes the worker attend  lost revenue (CLP/yr)
#  L1c coordinator call             higher contact rate, ~10 min each   wasted coach hours
#  L2  default time slot            attendance by time of day           net value of policy
#  L3  session timing vs exam       readiness / attendance              unprepared workers at exam
#  L4  client terms (fee/confirm)   client sends committed workers      client no-show rate
#
# Run from the repository root:   Rscript R/noshow_analysis.R
# Input:  data/sessions.csv (de-identified, see data/README.md)
# Output: output/ (figures, tables, results.txt)
# =============================================================================
suppressPackageStartupMessages({
  library(dplyr); library(ggplot2); library(glmnet)
})
OUT <- "output"; dir.create(OUT, showWarnings = FALSE)
sink(file.path(OUT, "results.txt"), split = TRUE)
set.seed(2026)

# ---- Business assumptions ------------------------
PRICE           <- 87785  # CLP revenue per billed session (avg of last 12 months of invoices)
COACH_COST      <- 25000  # CLP coach cost of one session hour (assumed)
CALL_COST       <- 2500   # CLP coordinator time per confirmation call incl. retries (assumed)
CALL_EFFECT     <- 0.35   # relative reduction in no-show risk when called (assumed)
REMINDER_COST   <- 100    # CLP per automated WhatsApp/e-mail reminder (assumed)
REMINDER_EFFECT <- 0.15   # relative reduction of an automated reminder (assumed)
ESC_COST        <- 600    # CLP per escalation to the client's requester (assumed)
ESC_EFFECT      <- 0.25   # relative reduction of an escalation (assumed)
TRAIN_END       <- "2025-06"   # train 2024-01..2025-06, test 2025-07..end (out-of-time)
WORKDAYS_MONTH  <- 21.7

hdr <- function(x) cat("\n\n=====", x, "=====\n")
pct <- function(x, d = 1) paste0(round(100 * x, d), "%")
clp <- function(x) paste0("CLP ", format(round(x), big.mark = ".", decimal.mark = ",", scientific = FALSE))
auc <- function(p, y) { r <- rank(p); n1 <- sum(y); n0 <- sum(1 - y)
  (sum(r[y == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0) }
boot_ci <- function(p, y, B = 500) quantile(replicate(B, { i <- sample(seq_along(y), replace = TRUE)
  auc(p[i], y[i]) }), c(.025, .975))

# ---- Data -------------------------------------------------------------------
raw <- read.csv("data/sessions.csv", stringsAsFactors = FALSE)
END_MONTH <- max(raw$session_month)
last12 <- format(seq(as.Date(paste0(END_MONTH, "-01")), by = "-1 month", length.out = 12), "%Y-%m")
d_all <- raw |>
  mutate(lead_b = cut(lead_days, c(-Inf, 1, 3, 7, 14, Inf), labels = c("0-1d", "2-3d", "4-7d", "8-14d", "15d+")),
         gap_b = case_when(is.na(exam_gap_days) ~ "no exam date", exam_gap_days <= 0 ~ "same day/after",
                           exam_gap_days == 1 ~ "1 day before", exam_gap_days <= 3 ~ "2-3 days before",
                           TRUE ~ "4+ days before"),
         weekday = factor(weekday, levels = c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")),
         quarter = paste0(substr(session_month, 1, 4), "-Q", (as.integer(substr(session_month, 6, 7)) - 1) %/% 3 + 1),
         client_rate = (client_prior_noshows + 20 * 0.08) / (client_prior_sessions + 20),
         client_logit = qlogis(client_rate), log_client_n = log1p(client_prior_sessions),
         log_group = log1p(group_size),
         across(c(lead_b, gap_b, slot, role_group), ~ factor(as.character(.x))))
d <- filter(d_all, legacy_record == 0)          # 2021-2023 = legacy records, trend only
V_NOSHOW <- (1 - mean(d_all$rebooked_60d, na.rm = TRUE)) * PRICE + COACH_COST
l12 <- filter(d, session_month %in% last12)

# =============================================================================
# DESCRIPTIVE - what happened
# =============================================================================
hdr("DESCRIPTIVE")
cat("Sessions 2024+:", nrow(d), "| no-shows", sum(d$no_show), "(", pct(mean(d$no_show)), ")\n")
REBOOK <- mean(d_all$rebooked_60d, na.rm = TRUE)
cat("No-shows recovered by a later session within 60 days:", pct(REBOOK), "\n")
ns <- filter(d_all, no_show == 1)
cat("No-shows whose exam was 0-3 days later and never rebooked:",
    pct(mean(ns$rebooked_60d == 0 & !is.na(ns$exam_gap_days) & ns$exam_gap_days >= 0 & ns$exam_gap_days <= 3)), "\n")
cat("Economic cost of one no-show = (1 - rebook) * price + coach hour =", clp(V_NOSHOW), "\n")
by_year <- d_all |> group_by(year = substr(session_month, 1, 4)) |>
  summarise(sessions = n(), noshows = sum(no_show), rate = mean(no_show), .groups = "drop") |>
  mutate(cost = noshows * V_NOSHOW)
print(by_year |> mutate(rate = pct(rate), cost = clp(cost)) |> as.data.frame(), row.names = FALSE)
cat("Last 12 months: sessions", nrow(l12), "| no-shows", sum(l12$no_show), "| rate", pct(mean(l12$no_show)),
    "| cost", clp(sum(l12$no_show) * V_NOSHOW), "\n")

desc_tab <- function(var, data = d) data |> group_by(level = as.character(.data[[var]])) |>
  summarise(sessions = n(), noshows = sum(no_show), rate = mean(no_show), .groups = "drop") |>
  mutate(driver = var, .before = 1)
drivers <- bind_rows(lapply(c("lead_b", "gap_b", "slot", "weekday", "urgent_request", "role_group",
                              "rescheduled", "worker_prior_noshow"), desc_tab),
                     desc_tab("group_b", mutate(d, group_b = cut(group_size, c(0, 1, 5, 20, Inf),
                                                                 labels = c("1", "2-5", "6-20", "21+")))))
write.csv(drivers, file.path(OUT, "desc_drivers.csv"), row.names = FALSE)
cat("\nNo-show rate by driver (2024+):\n")
print(drivers |> mutate(rate = pct(rate)) |> as.data.frame(), row.names = FALSE)

conf <- d |> filter(session_month >= "2025-02") |>     # e-mail log exists from 2025-02
  group_by(confirmed_before_day, email_before_day) |>
  summarise(sessions = n(), noshows = sum(no_show), rate = mean(no_show), .groups = "drop")
cat("\nStatus before session day vs no-show (2025-02+):\n")
print(conf |> mutate(rate = pct(rate)) |> as.data.frame(), row.names = FALSE)

client_tab <- l12 |> group_by(client) |>
  summarise(sessions = n(), noshows = sum(no_show), rate = mean(no_show), .groups = "drop") |>
  arrange(desc(noshows)) |> mutate(cum_share = cumsum(noshows) / sum(noshows))
write.csv(client_tab, file.path(OUT, "desc_clients_last12m.csv"), row.names = FALSE)
cat("\nTop clients by no-shows (last 12 months, pseudonymised):\n")
print(head(client_tab |> mutate(rate = pct(rate), cum_share = pct(cum_share)), 5) |> as.data.frame(), row.names = FALSE)

# =============================================================================
# PREDICTIVE - who will not show up
# =============================================================================
hdr("PREDICTIVE")
fml0 <- ~ lead_b + gap_b + slot + weekday + urgent_request + special_slot + n_modules +
  has_management_module + has_technical_module + role_group + log_group + client_logit +
  log_client_n + worker_prior_sessions + worker_prior_noshow + rescheduled
fml1 <- update(fml0, ~ . + confirmed_before_day)       # T-1 model: adds confirmation status
mm <- function(f, df) model.matrix(f, model.frame(f, df, na.action = na.pass))[, -1]
tr <- d$session_month <= TRAIN_END; te <- !tr
yt <- d$no_show[te]
cat("Train 2024-01..", TRAIN_END, ":", sum(tr), "sessions (", pct(mean(d$no_show[tr])), ") | Test:",
    sum(te), "sessions,", sum(yt), "no-shows (", pct(mean(yt)), ")\n")

fit <- function(f) { X <- mm(f, d)
  cv <- cv.glmnet(X[tr, ], d$no_show[tr], family = "binomial", alpha = 1, nfolds = 5, type.measure = "auc")
  list(cv = cv, X = X, p = as.numeric(predict(cv, X, s = "lambda.min", type = "response"))) }
m0 <- fit(fml0); m1 <- fit(fml1)
pt <- m0$p[te]; pt1 <- m1$p[te]
cat("At-booking model   test AUC", round(auc(pt, yt), 3), "(95% CI", paste(round(boot_ci(pt, yt), 2), collapse = "-"), ")\n")
cat("Evening-before model test AUC", round(auc(pt1, yt), 3), "(95% CI", paste(round(boot_ci(pt1, yt), 2), collapse = "-"), ")\n")
cat("Calibration (at booking): mean predicted", pct(mean(pt)), "vs observed", pct(mean(yt)), "\n")

dt <- d[te, ]
simple <- dt$worker_prior_noshow == 1 | dt$lead_days >= 4 | dt$slot %in% c("18-20h", "08h")
cat("Simple rule (previous no-show OR booked >=4d ahead OR 08h/18-20h): flags", pct(mean(simple)),
    "| captures", pct(sum(yt[simple]) / sum(yt)), "of no-shows\n")
unconf <- dt$confirmed_before_day == 0
cat("Unconfirmed the day before:", pct(mean(unconf)), "of sessions | captures", pct(sum(yt[unconf]) / sum(yt)),
    "| rate", pct(mean(yt[unconf])), "vs", pct(mean(yt[!unconf])), "\n")

capture_at <- function(p, share) { o <- order(-p); k <- round(share * length(p)); sum(yt[o][1:k]) / sum(yt) }
cat("Contact 30% riskiest -> reach: at-booking", pct(capture_at(pt, .3)), "| evening-before", pct(capture_at(pt1, .3)), "\n")

dec <- data.frame(p = pt1, y = yt) |> mutate(decile = ntile(-p, 10)) |> group_by(decile) |>
  summarise(sessions = n(), noshows = sum(y), observed = mean(y), predicted = mean(p), .groups = "drop") |>
  mutate(cum_capture = cumsum(noshows) / sum(noshows))
write.csv(dec, file.path(OUT, "pred_deciles_test.csv"), row.names = FALSE)

cf <- as.matrix(coef(m1$cv, s = "lambda.min"))
drv <- data.frame(feature = rownames(cf), coef = cf[, 1]) |> filter(coef != 0, feature != "(Intercept)") |>
  mutate(odds_multiplier = round(exp(coef), 2)) |> arrange(desc(abs(coef)))
write.csv(drv, file.path(OUT, "pred_model_drivers.csv"), row.names = FALSE)

# =============================================================================
# PRESCRIPTIVE - what to do today
# =============================================================================
hdr("PRESCRIPTIVE")
# Act on session i  <=>  risk_i * effect * V_NOSHOW > cost
#   false positive cost (acting on someone who would have come) = cost of the action
#   false negative cost (missing a no-show we could have saved)  = effect * V_NOSHOW
levers <- data.frame(lever = c("L1a automated reminder", "L1b escalate unconfirmed", "L1c coordinator call"),
                     cost = c(REMINDER_COST, ESC_COST, CALL_COST),
                     effect = c(REMINDER_EFFECT, ESC_EFFECT, CALL_EFFECT)) |>
  mutate(fp_cost = cost, fn_cost = effect * V_NOSHOW, break_even_risk = cost / (effect * V_NOSHOW))
write.csv(levers, file.path(OUT, "presc_break_even.csv"), row.names = FALSE)
print(levers |> mutate(fp_cost = clp(fp_cost), fn_cost = clp(fn_cost), break_even_risk = pct(break_even_risk)))

test_months <- n_distinct(dt$session_month)
VOL <- c(last12m = nrow(l12), peak2025 = sum(substr(d$session_month, 1, 4) == "2025"))
eval_pol <- function(sel, eff, cost) c(n = sum(sel), share = mean(sel), noshows_reached = sum(yt[sel]),
                                       net = eff * V_NOSHOW * sum(yt[sel]) - cost * sum(sel))
reserve <- unconf & (dt$worker_prior_noshow == 1 | dt$lead_days >= 8)
pol <- as.data.frame(rbind(
  `Automated reminder to all`            = eval_pol(rep(TRUE, length(yt)), REMINDER_EFFECT, REMINDER_COST),
  `Escalate unconfirmed at T-1`          = eval_pol(unconf, ESC_EFFECT, ESC_COST),
  `Call reserved group (unconf. & prior no-show or lead>=8d)` = eval_pol(reserve, CALL_EFFECT, CALL_COST),
  `Call top-30% by at-booking risk`      = eval_pol(rank(-pt) <= 0.3 * length(yt), CALL_EFFECT, CALL_COST),
  `Call all unconfirmed at T-1`          = eval_pol(unconf, CALL_EFFECT, CALL_COST),
  `Call everyone`                        = eval_pol(rep(TRUE, length(yt)), CALL_EFFECT, CALL_COST)))
for (v in names(VOL)) pol[[paste0("net_per_year_", v)]] <- pol$net / length(yt) * VOL[[v]]
write.csv(cbind(policy = rownames(pol), pol), file.path(OUT, "presc_policies.csv"), row.names = FALSE)
cat("\nPolicies on test period (realised outcomes), scaled to annual volume (",
    paste(names(VOL), VOL, sep = "=", collapse = ", "), "sessions/yr):\n")
print(pol |> mutate(share = pct(share), across(starts_with("net"), clp)))
cat("Reserved-call workload:", round(sum(reserve) / (test_months * WORKDAYS_MONTH), 2), "calls/working day | rate",
    pct(mean(yt[reserve])), "\n")
cat("Combined reminder + escalation expected reduction:",
    pct(1 - (1 - REMINDER_EFFECT) * (1 - ESC_EFFECT * sum(yt[unconf]) / sum(yt))), "\n")

# Lever evidence: adjusted association of confirmation with no-show (optimistic: selection bias)
eff_m <- glm(no_show ~ confirmed_before_day + client_logit + worker_prior_noshow + lead_b + slot +
               urgent_request + log_group, family = binomial, data = d)
cat("Adjusted odds ratio, confirmed before session day:", round(exp(coef(eff_m)["confirmed_before_day"]), 2),
    "(95% CI", paste(round(exp(confint.default(eff_m)["confirmed_before_day", ]), 2), collapse = "-"), ")\n")

# Sensitivity of the call decision to the assumptions
sens <- expand.grid(effect = c(0.15, 0.25, 0.35, 0.50), call_cost = c(1500, 2500, 5000)) |>
  rowwise() |>
  mutate(t_star = call_cost / (effect * V_NOSHOW), share_called = mean(pt1 >= t_star),
         net_per_year_last12m = (effect * V_NOSHOW * sum(yt[pt1 >= t_star]) - call_cost * sum(pt1 >= t_star)) /
           length(yt) * VOL[["last12m"]]) |> ungroup()
write.csv(sens, file.path(OUT, "presc_sensitivity_calls.csv"), row.names = FALSE)

# L2 slot lever: does the in-sample slot pattern hold out of time?
ev <- dt$slot == "18-20h"
cat("\nL2 slot check (test): evening 18-20h no-show", pct(mean(yt[ev])), "vs other slots", pct(mean(yt[!ev])), "\n")
cat("L3 timing: share of sessions already scheduled 1 day before exam:", pct(mean(d$gap_b == "1 day before")), "\n")
cat("L4 client concentration: top client =", pct(client_tab$cum_share[1]), "of last-12m no-shows; top 3 =",
    pct(client_tab$cum_share[3]), "| 50% no-show fee would bill", clp(0.5 * PRICE * sum(l12$no_show)), "/yr\n")
cat("Overbooking: expected no-shows per slot-day (last 12m):",
    round(mean(l12$slot_day_sessions, na.rm = TRUE) * mean(l12$no_show), 2), "\n")

# =============================================================================
# Figures (static PNG; the CSV tables are the table view)
# =============================================================================
BLUE <- "#257de0"; ORANGE <- "#f47230"; GREY <- "#9c9c9c"; INK <- "#191919"; INK2 <- "#666666"
th <- theme_minimal(base_size = 11) +
  theme(panel.grid.major.x = element_blank(), panel.grid.minor = element_blank(),
        panel.grid.major.y = element_line(colour = "#e6e6e6", linewidth = 0.3),
        axis.text = element_text(colour = INK2), axis.title = element_text(colour = INK2),
        plot.title = element_text(face = "bold", colour = INK), plot.subtitle = element_text(colour = INK2),
        plot.caption = element_text(colour = INK2, hjust = 0), plot.title.position = "plot")
save <- function(p, f, w = 7, h = 4) ggsave(file.path(OUT, f), p, width = w, height = h, dpi = 150, bg = "white")
bar <- function(df, title, sub, f) save(
  ggplot(df, aes(level, rate)) + geom_col(fill = BLUE, width = 0.6) +
    geom_text(aes(label = paste0(round(100 * rate, 1), "%")), vjust = -0.4, size = 3.2, colour = INK) +
    scale_y_continuous(labels = scales::percent, expand = expansion(mult = c(0, 0.15))) +
    labs(title = title, subtitle = sub, x = NULL, y = NULL) + th, f)

q <- d_all |> group_by(quarter) |> summarise(n = n(), rate = mean(no_show), .groups = "drop") |> filter(n >= 30)
save(ggplot(q, aes(quarter, rate, group = 1)) + geom_line(colour = BLUE, linewidth = 0.7) +
       geom_point(colour = BLUE, size = 2) + scale_y_continuous(labels = scales::percent, limits = c(0, NA)) +
       labs(title = "No-show rate per quarter", subtitle = "Share of preparation sessions ending in a no-show",
            x = NULL, y = NULL, caption = "Quarters with >= 30 sessions. 2021-2023 = legacy records (lower data quality).") +
       th + theme(axis.text.x = element_text(angle = 45, hjust = 1)), "fig1_noshow_trend.png")
bar(filter(drivers, driver == "lead_b"), "No-shows rise with booking lead time",
    "No-show rate by days between request and session (2024+)", "fig2_lead_time.png")
bar(filter(drivers, driver == "slot", sessions >= 100), "Slot pattern in-sample (does not hold out of time)",
    "No-show rate by session time slot (2024+)", "fig3_slot.png")
cf_tab <- conf |> mutate(level = factor(case_when(confirmed_before_day == 1 ~ "Confirmed by coordinator",
                                                  email_before_day == 1 ~ "E-mail sent, not confirmed",
                                                  TRUE ~ "No e-mail, not confirmed"),
                                        levels = c("Confirmed by coordinator", "No e-mail, not confirmed",
                                                   "E-mail sent, not confirmed"))) |>
  group_by(level) |> summarise(rate = sum(noshows) / sum(sessions), .groups = "drop")
bar(cf_tab, "Unconfirmed sessions are 3x more likely to be no-shows",
    "No-show rate by status before session day (Feb-2025 onwards)", "fig4_confirmation.png")

gain_df <- function(p, label) { o <- order(-p)
  data.frame(share = c(0, seq_along(o)) / length(o), capture = c(0, cumsum(yt[o])) / sum(yt), model = label) }
gain <- bind_rows(gain_df(pt, "At booking (pre-contact risk)"),
                  gain_df(pt1, "Evening before (adds confirmation status)"))
lab <- gain |> group_by(model) |> slice(which.min(abs(share - 0.3))) |> ungroup()
save(ggplot(gain, aes(share, capture, colour = model)) +
       geom_abline(slope = 1, intercept = 0, colour = GREY, linetype = "dashed") +
       geom_line(linewidth = 0.7) + geom_point(data = lab, size = 2.5) +
       geom_text(data = lab, aes(label = paste0(round(100 * capture), "%")), colour = INK, size = 3.2,
                 hjust = -0.3, vjust = 1.2, show.legend = FALSE) +
       annotate("text", x = 0.78, y = 0.70, label = "random", colour = INK2, size = 3.2) +
       scale_colour_manual(values = c(ORANGE, BLUE), name = NULL) +
       scale_x_continuous(labels = scales::percent) + scale_y_continuous(labels = scales::percent) +
       labs(title = "Confirmation status is the strongest early-warning signal",
            subtitle = "Out-of-time test: share of no-shows reached vs share of sessions contacted",
            x = "Sessions contacted (riskiest first)", y = "No-shows reached") + th +
       theme(panel.grid.major.x = element_line(colour = "#e6e6e6", linewidth = 0.3),
             legend.position = "top", legend.justification = "left"), "fig5_gains.png")

pp <- pol |> mutate(policy = factor(rownames(pol), levels = rev(rownames(pol))))
save(ggplot(pp, aes(net_per_year_last12m, policy)) + geom_col(fill = BLUE, width = 0.6) +
       geom_vline(xintercept = 0, colour = INK2) +
       geom_text(aes(label = paste0(round(net_per_year_last12m / 1e6, 2), "M"),
                     hjust = ifelse(net_per_year_last12m >= 0, -0.15, 1.15)), size = 3.2, colour = INK) +
       scale_x_continuous(labels = function(x) paste0(x / 1e6, "M"), expand = expansion(mult = 0.25)) +
       labs(title = "Cheap automated levers pay off; broad call programmes do not",
            subtitle = "Net value per year (CLP) at current volume, test-period outcomes", x = NULL, y = NULL) +
       th + theme(panel.grid.major.y = element_blank(),
                  panel.grid.major.x = element_line(colour = "#e6e6e6", linewidth = 0.3)),
     "fig6_policy_value.png", w = 8, h = 4)
sink()
