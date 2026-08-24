# Run shappley values

library(dplyr)
#library(caret)
library(rsample)
library(themis)
library(tidymodels)
library(colino)
library(fastshap)
library(shapviz)

setwd("../R")

#source("R/evaluation_functions.R")
load("sessions/analysis.RData")

model_prd <- readRDS("cache/model_prd.rds")

print("Calculating SHAP values...")

myArgs <- commandArgs(trailingOnly = TRUE)
print("My args are:")

saveRDS(myArgs, "myargs.rds")


#json <- '{"id": 1, "name": "Customer_1", "status": "Not Subscribed", "telephone": "+351900000000", "age": 30, "job": "admin.", "marital": "married", "education": "university.degree", "default": "no", "housing": "yes", "loan": "yes", "contact": "cellular", "last_contact_date": "2025-05-31", "month": "may", "day_of_week": "mon", "campaign": 4, "days_since_last_contact": "not_contacted", "previous": 0, "poutcome": "nonexistent", "emp.var.rate": -1.8, "cons.price.idx": 92.893, "cons.conf.idx": -46.2, "euribor3m": 1.354, "nr.employed": 5099.1, "outcome": "Yes", "truth_label_at": "2025-05-31 17:24:13.072498", "predicted_score": null, "predicted_label": null, "predicted_at": "2025-05-31 17:24:13.072498", "customer_partition": "train", "excluded": 0, "excluded_at": null, "updated_at": "2025-05-31 17:24:13.072498", "created_at": "2025-05-31 17:24:13.072498"}'
#dt_new <- jsonlite::fromJSON(json)

dt_new <- jsonlite::fromJSON(myArgs[1])
saveRDS(dt_new, "dt_new.rds")


dt_new <- bind_rows(dt_new)
saveRDS(dt_new, "dt_new_bind_rows.rds")
dt_new <- readRDS("dt_new_bind_rows.rds")
ids <- dt_new$id

# process days_since_last_contact

if("days_since_last_contact" %in% colnames(dt_new)) {
  
  days_since_last_contact <- dt_new$days_since_last_contact
  days_since_last_contact[days_since_last_contact == 999] <- NA
  days_since_last_contact[days_since_last_contact %in% c(0:5)] <- "0-5"
  days_since_last_contact[days_since_last_contact %in% c(6:10)] <- "6-10"
  days_since_last_contact[days_since_last_contact %in% c(11:19)] <- "10-19"
  days_since_last_contact[days_since_last_contact >= 20] <- "20-more"
  days_since_last_contact[is.na(days_since_last_contact)] <- "not_contacted"
  
  dt_new$days_since_last_contact <- days_since_last_contact
  
} else {
  
  dt_new$days_since_last_contact <- "not_contacted"
  
}


dt_new <- dt_new %>% mutate(across(where(is.character), as.factor))

dt_new_prepd <- model_prd$rec %>% recipes::prep() %>% recipes::bake(new_data = dt_new)

if("outcome" %in% colnames(dt_new_prepd)) {
  dt_new_prepd <- dt_new_prepd %>% select(-outcome, -id)
}


#dt_train <- models$rf$dt_train


# Compute shapley values 
# 1 Positive class == No (first column)
# 2 Positive class == Yes (second column)



dt_train <- model_prd$rec %>% 
  recipes::prep() %>% 
  recipes::juice() %>% 
  select(-outcome)


predict_function <-  function(model, newdata) {
  predict(model, newdata, type = "prob") %>% purrr::pluck(., 2)
}

dt_train_df <- as.data.frame(dt_train)
dt_train_df

dt_new_prepd_df <- as.data.frame(dt_new_prepd)
dt_new_prepd_df




start_time <- Sys.time()
set.seed(1234)
shap <- fastshap::explain(model_prd$final_model$fit$fit, 
                          X = dt_train_df,
                          pred_wrapper = predict_function,
                          newdata = dt_new_prepd_df,
                          nsim = 10)

shap
stop_time <- Sys.time()

print(paste("Time taken for SHAP calculation:", stop_time - start_time))


shap_df <- shap %>% 
  as.data.frame()

shap_df$id <- ids

cat(jsonlite::toJSON(shap_df))



