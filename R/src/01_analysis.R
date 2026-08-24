# With bagging impute

# Load libraries ----
library(dplyr)
library(tidymodels)

# --------
source("src/analyses_functions.R")

dt <- readRDS("cache/bank-additional-full-preprocessed.rds")
dim(dt)

summary(dt %>% select(nr.employed:emp.var.rate))

# MODELS ----

models <- list()

models$lasso <- dt %>% 
  split_data() %>% 
  generate_folds() %>% 
  lasso_specs() %>% 
  run_lasso() %>% 
  select_best_lasso()


#models$rf10 <- dt %>% 
#  split_data() %>% 
#  generate_folds() %>% 
#  rf_specs10() %>% 
#  run_rf() %>% 
#  select_best_rf()



models$rf <- dt %>% 
  split_data() %>% 
  generate_folds() %>% 
  rf_specs() %>% 
  run_rf() %>% 
  select_best_rf()


models$dt <- dt %>% 
  split_data() %>% 
  generate_folds() %>% 
  dt_specs() %>% 
  run_dt() %>% 
  select_best_dt()


# save models ----
save.image("sessions/analysis.RData")













