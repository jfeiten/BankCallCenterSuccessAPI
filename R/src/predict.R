# call an api in local host port 8000

# Run shappley values

library(dplyr)
#library(rsample)
library(themis)
library(tidymodels)
library(colino)
library(fastshap)
library(shapviz)

library(jsonlite)

setwd("../R")
print("-----------------------------------")
print(getwd())


source("src/evaluation_functions.R")

model_prd <- readRDS("cache/model_prd.rds")

print("Running predict.R")

myArgs <- commandArgs(trailingOnly = TRUE)
print("My args are:")
#print(myArgs)
saveRDS(myArgs, "myargs.rds")


#json <- '{"id": 1, "name": "Customer_1", "status": "Not Subscribed", "telephone": "+351900000000", "age": 30, "job": "admin.", "marital": "married", "education": "university.degree", "default": "no", "housing": "yes", "loan": "yes", "contact": "cellular", "last_contact_date": "2025-05-31", "month": "may", "day_of_week": "mon", "campaign": 4, "days_since_last_contact": "not_contacted", "previous": 0, "poutcome": "nonexistent", "emp.var.rate": -1.8, "cons.price.idx": 92.893, "cons.conf.idx": -46.2, "euribor3m": 1.354, "nr.employed": 5099.1, "outcome": "Yes", "truth_label_at": "2025-05-31 17:24:13.072498", "predicted_score": null, "predicted_label": null, "predicted_at": "2025-05-31 17:24:13.072498", "customer_partition": "train", "excluded": 0, "excluded_at": null, "updated_at": "2025-05-31 17:24:13.072498", "created_at": "2025-05-31 17:24:13.072498"}'
#dt_new <- jsonlite::fromJSON(json)

dt_new <- jsonlite::fromJSON(myArgs[1])
saveRDS(dt_new, "dt_new.rds")

dt_new <- bind_rows(dt_new)
saveRDS(dt_new, "dt_new_bind_rows.rds")




# Compute shapley values 
# 1 Positive class == No (first column)
# 2 Positive class == Yes (second column)

predict_function <-  function(model, newdata) {
  predict(model, newdata, type = "prob") %>% pluck(., 2)
}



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





# verify which columns should be factors based on the recipe



dt_new <- dt_new %>% mutate(across(where(is.character), as.factor))

X <- model_prd$rec %>% recipes::prep() %>% recipes::bake(new_data = dt_new)

if("outcome" %in% colnames(X)) {
  X <- X %>% select(-outcome)
}



my_preds <- predict_function(model_prd$final_model$fit$fit, X)

# predict the label using predict function 
predicted_label <- predict(model_prd$final_model$fit$fit, X, type = "class")
predicted_label <- predicted_label$.pred_class

output <- list(
  prediction = my_preds[1], # Replace with your calculated predicted_score
  predicted_label = predicted_label[1] # Replace with your calculated predicted_label
)

# Convert to JSON and print to standard output
cat(jsonlite::toJSON(output))

#{
#  "name":"Customer_1", "telephone":"+351900000000", "age":30, "job":"admin.", "marital_status":"married", "education":"university.degree", "has_default_credit":"no", "has_housing_loan":"yes", "has_personal_loan":"yes", "contact_type":"cellular", "last_contact_date":"2025-05-31", "last_contact_month":"may", "last_contact_day_of_week":"mon", "campaign":4, "last_contact_days":"not_contacted", "previous_number_of_contacts":0, "previous_outcome":"nonexistent", "emp_var_rate":-1.8, "cons_price_idx":92.893, "cons_conf_idx":-46.2, "euribor3m":1.354, "nr_employed":5099.1, "status":"Not Subscribed", "predicted_score":null, "predicted_label":null, "truth_label":"Yes", "customer_partition":"train", "excluded":false, "excluded_at":null, "updated_at":"2025-05-31 17:24:13.072498", "created_at":"2025-05-31 17:24:13.072498", "predicted_at":"2025-05-31 17:24:13.072498", "truth_label_at":"2025-05-31 17:24:13.072498"
#}

