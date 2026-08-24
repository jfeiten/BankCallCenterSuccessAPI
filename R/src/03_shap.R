# Run shappley values

library(dplyr)
library(caret)
library(rsample)
library(themis)
library(tidymodels)
library(colino)
library(fastshap)
library(shapviz)

source("R/evaluation_functions.R")

#load("sessions/evaluate_model_19012025.RData")
load("sessions/analysis.RData")

model_obj <- models$rf %>%
  rename_model_obj() %>%
  finalize_wf() %>%
  obtain_last_fit() 

final_wf <- model_obj$final_wf
final_model <- extract_workflow(model_obj$final_fit)


dt_train <- models$rf$dt_train


# Compute shapley values 
# 1 Positive class == No (first column)
# 2 Positive class == Yes (second column)

predict_function_rf <-  function(model, newdata) {
  predict(model, newdata, type = "prob") %>% pluck(., 2)
}


X <- model_obj$rec %>% recipes::prep() %>% recipes::juice() %>% select(-outcome)


# Check if the model is a random forest


my_preds <- predict_function_rf(final_model$fit$fit, X)


set.seed(1234)
shap <- fastshap::explain(final_model$fit$fit, 
                          X = X,
                          pred_wrapper = predict_function_rf,
                          nsim = 10)


fastshap::explain(final_model$fit$fit,
                  X = X,
                  pred_wrapper = predict_function_rf,
                  )

#beepr::beep()

save.image("sessions/analysis_shap.RData")
#load("sessions/analysis_shap.RData")


# Plot SHAP values ----
library(shapviz)
shv <- shapviz(shap, X = X)


sv_importance(shv, show_numbers = TRUE, max_display = 30L)
sv_importance(shv, kind = "beeswarm", show_numbers = TRUE)

# Aggregated force plot
sv_force(shv)
sv_dependence(shv, v = colnames(X))

# Aggregated waterfall
#sv_waterfall(shp, shp$X$color == "D") +
#  theme(axis.text = element_text(size = 11))

# SHAP dependence plots
color_var_param <- "euribor3m"



age_sdplot <- sv_dependence(shv, v = "previous", color_var = color_var_param, viridis_args = list(option = "viridis"), alpha = 0.5)
alcool_sdplot <- sv_dependence(shv, v = "nr.employed", color_var = color_var_param, viridis_args = list(option = "viridis"), alpha = 0.5)
disorders_sdplot <- sv_dependence(shv, v = "emp.var.rate", color_var = color_var_param, viridis_args = list(option = "viridis"), alpha = 0.5)
news_sdplot <- sv_dependence(shv, v = "contact", color_var = color_var_param, viridis_args = list(option = "viridis"), alpha = 0.5)
ndisorders_sdplot <- sv_dependence(shv, v = "poutcome", color_var = color_var_param, viridis_args = list(option = "viridis"), alpha = 0.5)
education_sdplot <- sv_dependence(shv, v = "cons.conf.idx", color_var = color_var_param, viridis_args = list(option = "viridis"), alpha = 0.5)
income_sdplot <- sv_dependence(shv, v = "month", color_var = color_var_param, viridis_args = list(option = "viridis"), alpha = 0.5)
day_sdplot <- sv_dependence(shv, v = "day_of_week", color_var = color_var_param, viridis_args = list(option = "viridis"), alpha = 0.5)



change_plot <- function(p){
  p + theme_bw() + theme(axis.text.x = element_text(angle = 45, vjust = 1, hjust = 1)) +  
    theme(
    panel.background = element_blank(),    # Remove panel background
    panel.grid.major = element_blank(),    # Remove major grid lines
    panel.grid.minor = element_blank(),    # Remove minor grid lines
    plot.background = element_blank()      # Remove plot background
  ) + geom_hline(yintercept = 0, linetype = "dashed", color = "darkgrey") 
}

gridExtra::grid.arrange(
  age_sdplot %>% change_plot(),
  alcool_sdplot %>% change_plot(),
  disorders_sdplot %>% change_plot(),
  news_sdplot %>% change_plot(),
  ncol = 2)



gridExtra::grid.arrange(
  
  ndisorders_sdplot %>% change_plot(),
  income_sdplot %>% change_plot(),
  day_sdplot %>% change_plot(),
  education_sdplot %>% change_plot(),
  ncol = 2
)



# 2D dependece plots ----


sv_dependence2D(
  shv,
  x = "euribor3m",
  y = c(
    "previous",
    "nr.employed",
    "emp.var.rate",
    "contact",
    "poutcome",
    "cons.conf.idx",
    "month",
    "day_of_week"
    
  ),
  alpha = 0.7
)



#save.image("sessions/main4_srq_shap.RData")
#load("sessions/main4_srq_shap.RData")

#https://www.hfshr.xyz/posts/2020-06-07-variable-importance-with-fastshap/
#https://stackoverflow.com/questions/71662140/create-shap-plots-for-tidymodel-objects
