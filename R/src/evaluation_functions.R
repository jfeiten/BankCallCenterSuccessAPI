# Evaluation of the best models

library(tidymodels)


source("src/functions.R")



set.seed(1)

# Final workflow ---------------------------------------------------------------

rename_model_obj <- function(obj){
  
  names(obj)[grep("grid", names(obj))] <- "grid"
  names(obj)[grep("spec", names(obj))] <- "spec"
  names(obj)[grep("rec", names(obj))] <- "rec"
  names(obj)[grep("wf", names(obj))] <- "wf"
  names(obj)[grep("_rs", names(obj))] <- "rs"
  names(obj)[grep("best", names(obj))] <- "best"
  
  print(names(obj))
  obj
}


finalize_wf <- function(obj){

  obj$final_wf <- 
    obj$wf %>% 
    finalize_workflow(obj$best)
  
  obj

}



obtain_last_fit <- function(obj){

  set.seed(1)
  
  obj$final_fit <- 
    obj$final_wf %>%
    last_fit(obj$obj_split)
  
  
  obj
}



# Final fit --------------------------------------------------------------------

obtain_model_metrics <- function(obj){
  
  obj$metrics <- obj$final_fit %>%
    collect_metrics()
  
  obj
}


obtain_model_cf <- function(obj){
  
  obj$cf <- obj$final_fit %>% 
    collect_predictions() %>% 
    conf_mat(truth = outcome, estimate = .pred_class)
  
  obj
  
}


# Choose best model ----
#best_model <- "log"

#final_fit <- switch(best_model,
#                    log = final_fit_log,
#                    rf = final_fit_rf,
#                    dt = final_fit_dtree)




# Performance metrics ----

get_perf_cutoff_results <- function(obj){
  
  
  perf_cutoff_res <- map(seq(0.1, 0.9, by = 0.1), mdl = obj$final_fit, get_perf_by_cutoff) %>% bind_rows()
  obj$perf_cutoff_res <- round(perf_cutoff_res, 2)
  
  obj
  
  
}

obtain_roc <- function(obj){
  
  roc_ci <- calculateROC(obj$final_fit)
  roc_ci
  
  
  final_result <- obj$final_fit %>% collect_metrics()
  final_result
  
  test_auc <- round(final_result$.estimate[2], 2)
  test_auc
  
  obj$test_auc_str <- paste0("Test AUC: \n", 
                         test_auc,
                         " (", 
                         roc_ci[2], 
                         " - ", 
                         roc_ci[3],
                         ")")
  obj
  
}




# Plot ROC 

plot_roc <- function(obj){
 
  obj$final_fit %>%
    collect_predictions() %>% 
    roc_curve(event_level = "second", truth = outcome, .pred_Yes) %>% 
    ggplot(
      aes(
        x = 1 - specificity, 
        y = sensitivity
      )
    ) + # plot with 2 ROC curves for each model
    geom_path(show.legend = FALSE, alpha = 0.6, size = 1.2) +
    geom_abline(slope = 1, intercept = 0, size = 0.4) +
    scale_color_manual(values = c("#48466D", "#3D84A8")) +
    coord_fixed() +
    cowplot::theme_cowplot() +
    annotate(geom = "text", 
             x = 0.75, 
             y = 0.25,
             size = 5,
             label = obj$test_auc_str, 
             color = "#333333")
  
   
}



#final_fit %>% 
#  extract_fit_parsnip() %>% 
#  vip::vip(num_features = 25)

# main_final_model

plot_vip_importance <- function(obj){
  
  
  final_model <- extract_workflow(obj$final_fit)
  final_model
  
    final_model %>% 
      extract_fit_parsnip() %>% 
      vip::vip(num_features = 25)
    
}


coefs <- function(obj){
  
  
  final_model <- extract_workflow(obj$final_fit)
  final_model
  
  fitted_model <- extract_fit_parsnip(final_model)
  coefficients <- broom::tidy(fitted_model)
  coefficients %>% filter(estimate != 0)
  
  
}


extractCoeff <- function(obj){
  
  
  final_model <- extract_workflow(obj$final_fit)
  
  
  #if(best_model == "rf"){
  #  
  #  final_model %>% 
  #    extract_fit_parsnip() %>% 
  #    vip::vip(num_features = 100)
  #  
  #}
  
  # if glmnet ----
  
  
  fitted_model <- extract_fit_parsnip(final_model)
  coefficients <- broom::tidy(fitted_model)
  
  coefficients %>% 
    filter(estimate != 0) %>% 
    filter(term != "(Intercept)")
  
}

  
  
plotCoeff <- function(coef_df, title){
  
  
  ggplot2::ggplot(coef_df, aes(x = term, y = estimate)) +
    geom_bar(stat = "identity", fill = "blue", color = "black") +
    coord_flip() +
    labs(title = title, x = "Feature", y = "Coefficient")
  
}



orderDF <- function(df){
  
  df <- df %>%
    mutate(term = factor(term, 
                         levels = df %>%
                           arrange(estimate) %>%
                           pull(term)))
  
  df
  
}



getResults <- function(obj){
  
  res <- list()
  
  
  if(!is.null(obj$grid)){
    res$coeff <- extractCoeff(obj)
    
    res$plot_coeff <- res$coeff %>% orderDF() %>% plotCoeff(" ")
  } else {
    res$coeff <- NULL
    res$plot_coeff <- NULL
  }
  
  res$plot_vip <- plot_vip_importance(obj)
  res$plot_roc <- plot_roc(obj)
  
  res
  
}

get_rs <- function(x){
  x$rs
}
