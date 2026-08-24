# Run shappley values

library(dplyr)
library(rsample)
library(themis)
library(tidymodels)
library(colino)
library(fastshap)
library(shapviz)

library(jsonlite)

source("R/evaluation_functions.R")

model_prd <- readRDS("cache/model_prd.rds")

myArgs <- commandArgs(trailingOnly = TRUE)
print("My args are:")
print(myArgs)

input <- list(
  json = myArgs[1]
)

# parse json to dataframe
dt_new <- jsonlite::fromJSON(input$json)

print(dt_new) 


# Compute shapley values 
# 1 Positive class == No (first column)
# 2 Positive class == Yes (second column)

predict_function <-  function(model, newdata) {
  predict(model, newdata, type = "prob") %>% pluck(., 2)
}


X <- model_prd$rec %>% recipes::prep() %>% recipes::juice() %>% select(-outcome)

my_preds <- predict_function(model_prd$fit$fit, X)


print("call python API endpoint")
