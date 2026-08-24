# Performance ----
library(tidymodels)

source("src/evaluation_functions.R")
load("sessions/analysis.RData")

OUTCOME <- "outcome"
RUNNAME <- "run01"

path_results <- paste0("cache/", RUNNAME, "_", OUTCOME, "_models_results.rds")
path_results

path_performance <- paste0("cache/", RUNNAME, "_", OUTCOME, "_models_performance.rds")
path_performance

#models_results <- readRDS(path_results)
#models_performance <- readRDS(path_performance)


## Get performance ----

models_performance <- models %>%
  map(~ rename_model_obj(.x) %>% 
        finalize_wf() %>%
        obtain_last_fit() %>% 
        obtain_model_metrics() %>%
        obtain_model_cf() %>%
        get_perf_cutoff_results() %>%
        obtain_roc()
      
  )



#models_results <- srq_models_performance %>% map(getResults)

models_rs <- models_performance %>% map("rs")

best_results <- models_performance %>% map(~ .x$rs |> 
                                 tune::show_best(metric = "roc_auc",
                                                 n = 1)) %>% bind_rows()

best_results

best_models <- best_results %>% 
  mutate(analysis = names(models_rs)) %>% 
  #arrange(-mean) %>% 
  #select(analysis, mean, std_err, penalty, mtry, min_n, cost_complexity, tree_depth) %>% 
  mutate(mean = round(mean, 3),
         std_err = round(std_err, 3))


best_models <- best_models %>% arrange(-mean)
best_models



best_model <- best_models$analysis[1]
best_model

# SAVE CONFUSION MATRIX ----
best_model_cf <- models_performance[[best_model]]$cf
best_model_cf

#saveRDS(best_model_cf, "cache/main4_srq_best_model_cf.rds")

models_performance$rf$perf_cutoff_res



# train AUC
train_performance <- models_performance %>% map("metrics") %>% bind_rows(.id = "analysis") %>% select(-.config)

best_model_train_metrics <- models_performance[[best_model]]$metrics # lasso had the highest train AUC
plot_roc_obj <- models_performance[[best_model]] %>% plot_roc()
plot_roc_obj



ggsave("cache/main_model_plot_roc.png", width = 6, height = 4, units = "in", dpi = 300)


if(best_model == "lasso"){
  plot_coeff <- models_performance[[best_model]] %>% 
    extractCoeff() %>%
    orderDF() %>%
    plotCoeff("")} else {
      plot_coeff <- NULL
    }



plot_vip <- models_performance[[best_model]] %>% plot_vip_importance()

plot_vip

models_results <- list(
  train_performance = train_performance,
  best_model_train_metrics = best_model_train_metrics,
  best_plot_roc_obj = plot_roc_obj,
  best_plot_coeff = plot_coeff,
  best_plot_vip = plot_vip
)


models_performance$rf$perf_cutoff_res


gridExtra::grid.arrange(models_results$best_plot_roc_obj, 
                        if(!is.null(models_results$best_plot_coeff)){
                          models_results$best_plot_coeff} else {
                          models_results$best_plot_vip
                        })


models_results$best_plot_vip
models_results$best_plot_coeff



#saveRDS(models_results, path_results)
#saveRDS(models_performance, path_performance)

models_results <- readRDS(path_results)
models_results$best_plot_roc_obj

library(dplyr)
models_results$train_performance %>% arrange(-.estimate)



# export data split ----

# sample 25 rows from training set

#sample_train <- models$rf$dt_train %>% 
#  sample_n(25) %>% mutate(customer_partition = "train")

#sample_test <- models$rf$dt_test %>% 
#  sample_n(25) %>% mutate(customer_partition = "test")

#sample_data <- bind_rows(sample_train, sample_test)

#write.csv(sample_data, "../Python/data/sample_data.csv", row.names = FALSE)




