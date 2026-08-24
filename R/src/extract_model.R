library(dplyr)
library(rsample)
library(themis)
library(tidymodels)
library(colino)
library(fastshap)
library(shapviz)

source("src/evaluation_functions.R")

load("sessions/analysis.RData")

model_obj <- models$rf %>%
  rename_model_obj() %>%
  finalize_wf() %>%
  obtain_last_fit() 

final_wf <- model_obj$final_wf
final_model <- extract_workflow(model_obj$final_fit)


model_prd <- list(
  final_model = final_model,
  final_wf = final_wf,
  rec = model_obj$rec
)


saveRDS(model_prd, "cache/model_prd.rds")

