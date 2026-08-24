# feature descriptions ----

#1 - age (numeric)
#2 - job : type of job (categorical: "admin.","blue-collar","entrepreneur","housemaid","management","retired","self-employed","services","student","technician","unemployed","unknown")
#3 - marital : marital status (categorical: "divorced","married","single","unknown"; note: "divorced" means divorced or widowed)
#4 - education (categorical: "basic.4y","basic.6y","basic.9y","high.school","illiterate","professional.course","university.degree","unknown")
#5 - default: has credit in default? (categorical: "no","yes","unknown")
#6 - housing: has housing loan? (categorical: "no","yes","unknown")
#7 - loan: has personal loan? (categorical: "no","yes","unknown")

# related with the last contact of the current campaign:
#8 - contact: contact communication type (categorical: "cellular","telephone") 
#9 - month: last contact month of year (categorical: "jan", "feb", "mar", ..., "nov", "dec")
#10 - day_of_week: last contact day of the week (categorical: "mon","tue","wed","thu","fri")
#11 - duration: last contact duration, in seconds (numeric). Important note:  this attribute highly affects the output target (e.g., if duration=0 then y="no"). Yet, the duration is not known before a call is performed. Also, after the end of the call y is obviously known. Thus, this input should only be included for benchmark purposes and should be discarded if the intention is to have a realistic predictive model.

# other attributes:
#12 - campaign: number of contacts performed during this campaign and for this client (numeric, includes last contact)
#13 - pdays: number of days that passed by after the client was last contacted from a previous campaign (numeric; 999 means client was not previously contacted)
#14 - previous: number of contacts performed before this campaign and for this client (numeric)
#15 - poutcome: outcome of the previous marketing campaign (categorical: "failure","nonexistent","success")

# social and economic context attributes
#16 - emp.var.rate: employment variation rate - quarterly indicator (numeric)
#17 - cons.price.idx: consumer price index - monthly indicator (numeric)     
#18 - cons.conf.idx: consumer confidence index - monthly indicator (numeric)     
#19 - euribor3m: euribor 3 month rate - daily indicator (numeric)
#20 - nr.employed: number of employees - quarterly indicator (numeric)

#Output variable (desired target):
#  21 - y - has the client subscribed a term deposit? (binary: "yes","no")

# Load packages ----
library(dplyr)

# Load data ----
dt <- read.csv("data/bank-additional-full.csv", sep = ";")

dt$outcome <- dt$y %>% forcats::fct_recode(
  "No" = "no",
  "Yes" = "yes"
)

dt$outcome


dt$duration %>% summary()


# Preprocess data ----
dt <- dt %>% mutate(
  month = factor(month),
  day_of_week = factor(day_of_week),
  job = factor(job),
  marital = factor(marital),
  education = factor(education),
  default = factor(default),
  housing = factor(housing),
  loan = factor(loan),
  contact = factor(contact),
  poutcome = factor(poutcome)
) # Remove pdays as we have created a new feature





days_since_last_contact <- dt$pdays
  


days_since_last_contact[days_since_last_contact == 999] <- NA
days_since_last_contact[days_since_last_contact %in% c(0:5)] <- "0-5"
days_since_last_contact[days_since_last_contact %in% c(6:10)] <- "6-10"
days_since_last_contact[days_since_last_contact %in% c(11:19)] <- "10-19"
days_since_last_contact[days_since_last_contact >= 20] <- "20-more"
days_since_last_contact[is.na(days_since_last_contact)] <- "not_contacted"



dt$days_since_last_contact <- factor(days_since_last_contact) %>% relevel(ref = "not_contacted")

dt <- dt %>% select(-pdays, -y, -duration) # Remove pdays as we have created a new feature

levels(dt$days_since_last_contact)


dt %>% select(emp.var.rate:nr.employed) %>% purrr::map(table)


# Save preprocessed data ----
saveRDS(dt, "cache/bank-additional-full-preprocessed.rds")

# Load preprocessed data ----
dt <- readRDS("cache/bank-additional-full-preprocessed.rds")

table(dt$outcome, dt$previous)
prop.table(table(dt$outcome, dt$previous), margin = 1) %>% round(2)

dt %>% group_by(outcome) %>% 
  summarise(mean_n_previous_contacts = mean(previous, na.rm = TRUE)) %>% 
  mutate(mean_n_previous_contacts = round(mean_n_previous_contacts, 2))



str(dt)
levels(dt$marital)
levels(dt$education) %>% cat(sep = ", ")

