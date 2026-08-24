
get_data_srq <- function(){
  dts <- readRDS("cache/datasets.rds")
  dt <- dts$dt
  
  dt <- dt %>% filter(!is.na(Sexo))
  dt
}

get_data_ideation <- function(){
  
  dts <- readRDS("cache/datasets.rds")
  
  dt <- dts$dt_with_srqitens
  dt$SuicIdea <- dt$SuicIdea %>% forcats::fct_recode("No" = "0", "Yes" = "1")
  
  dt <- dt %>% rename("outcome" = "SuicIdea")
  
  dt <- dt %>% select(-sf_sum)
  
  dt
  
}



split_data <- function(dt){
  set.seed(1)
  
  # Split into training and test sets
  obj_split <- rsample::initial_split(data = dt,
                                      strata = "outcome",
                                      prop = 0.7)
  
  # Create the objects
  dt_train <- rsample::training(obj_split)
  dt_test <- rsample::testing(obj_split)
  
  list(dt = dt,
      obj_split = obj_split,
       dt_train = dt_train,
       dt_test = dt_test)
  
}


generate_folds <- function(obj){
  
  set.seed(1)
  dt_train <- obj$dt_train
  
  obj$folds <- rsample::vfold_cv(data = dt_train,
                             v = 5,
                             repeats = 10,
                             strata = "outcome")
  
  obj
  
}


lasso_specs <- function(obj){
  
  set.seed(1)
  
  # Create the tune grid
  obj$log_grid <- dials::grid_regular(
    dials::penalty(),
    levels = 10
  )
  
  # Specify logistic regression model (LASSO)
  obj$log_spec <- parsnip::logistic_reg(mixture = 1, penalty = tune::tune()) |> 
    parsnip::set_engine("glmnet") |> 
    parsnip::set_mode("classification")
  
  # Create recipe for LASSO model
  obj$log_rec <- recipes::recipe(outcome ~ ., data = obj$dt_train) |> 
    recipes::step_normalize(recipes::all_numeric_predictors()) |> 
    recipes::step_filter_missing(recipes::all_predictors(), threshold = 0.1) |> 
    recipes::step_impute_median(recipes::all_numeric_predictors()) |> 
    recipes::step_impute_mode(recipes::all_nominal_predictors()) |> 
    recipes::step_nzv(recipes::all_predictors()) |> 
    recipes::step_dummy(recipes::all_nominal_predictors(), one_hot = FALSE) |>
    themis::step_rose(outcome, seed = 1) #|> 
  #recipeselectors::step_select_roc(recipes::all_predictors(),
  #                                 outcome = "outcome",
  #                                 top_p = 10)
  
  
  # Create workflow for LASSO regression
  obj$log_wf <- workflows::workflow() |> 
    workflows::add_recipe(obj$log_rec) |> 
    workflows::add_model(obj$log_spec)
  
  obj
}

rf_specs10 <- function(obj){
  
  set.seed(1)
  
  # Specify random forest model
  obj$rf_spec <- parsnip::rand_forest(trees = 1000,
                                      min_n = tune::tune(),
                                      mtry = tune::tune()) |> 
    parsnip::set_engine("ranger", importance = "impurity") |> 
    parsnip::set_mode("classification")
  
  # Create recipe for the random forest model
  obj$rf_rec <- recipes::recipe(outcome ~ ., data = obj$dt_train) |> 
    recipes::step_filter_missing(recipes::all_predictors(), threshold = 0.1) |> 
    recipes::step_impute_median(recipes::all_numeric_predictors()) |> 
    recipes::step_impute_mode(recipes::all_nominal_predictors()) |> 
    recipes::step_nzv(recipes::all_predictors()) |> 
    themis::step_rose(outcome, seed = 1) |>
    colino::step_select_forests(recipes::all_predictors(),
                                         trees = 1000,
                                         mtry = round(sqrt(ncol(obj$dt_train |> 
                                                                  dplyr::select(
                                                                    -outcome,
                                                                  )))),
                                         min_n = 0.1,
                                         outcome = "outcome",
                                         top_p = 10)
  
  obj$rf_wf <- workflows::workflow() |> 
    workflows::add_recipe(obj$rf_rec) |> 
    workflows::add_model(obj$rf_spec)
  
  obj
  
}



rf_specs <- function(obj){
  
  set.seed(1)
  
  # Specify random forest model
  obj$rf_spec <- parsnip::rand_forest(trees = 1000,
                                  min_n = tune::tune(),
                                  mtry = tune::tune()) |> 
    parsnip::set_engine("ranger", importance = "impurity") |> 
    parsnip::set_mode("classification")
  
  # Create recipe for the random forest model
  obj$rf_rec <- recipes::recipe(outcome ~ ., data = obj$dt_train) |> 
    recipes::step_filter_missing(recipes::all_predictors(), threshold = 0.1) |> 
    recipes::step_impute_median(recipes::all_numeric_predictors()) |> 
    recipes::step_impute_mode(recipes::all_nominal_predictors()) |> 
    recipes::step_nzv(recipes::all_predictors()) |> 
    themis::step_rose(outcome, seed = 1) 
  
  obj$rf_wf <- workflows::workflow() |> 
    workflows::add_recipe(obj$rf_rec) |> 
    workflows::add_model(obj$rf_spec)
  
  obj
  
}

dt_specs <- function(obj){
  
  set.seed(1)
  
  # Decision tree ----
  obj$dt_spec <- parsnip::decision_tree(cost_complexity = tune::tune(),
                                    tree_depth = tune::tune(),
                                    min_n = tune::tune()) |> 
    parsnip::set_engine("rpart") |> 
    parsnip::set_mode("classification")
  
  # Create recipe for the random forest model
  obj$rf_rec <- recipes::recipe(outcome ~ ., data = obj$dt_train) |> 
    recipes::step_filter_missing(recipes::all_predictors(), threshold = 0.1) |> 
    recipes::step_impute_median(recipes::all_numeric_predictors()) |> 
    recipes::step_impute_mode(recipes::all_nominal_predictors()) |> 
    recipes::step_nzv(recipes::all_predictors()) |> 
    themis::step_rose(outcome, seed = 1) |>
    colino::step_select_forests(recipes::all_predictors(),
                                         trees = 1000,
                                         mtry = round(sqrt(ncol(obj$dt_train |> 
                                                                  dplyr::select(
                                                                    -outcome,
                                                                  )))),
                                         min_n = 0.1,
                                         outcome = "outcome",
                                         top_p = 10)
  
  
  obj$dt_wf <- workflows::workflow() |> 
    workflows::add_model(obj$dt_spec) |> 
    workflows::add_recipe(obj$rf_rec)
  
  obj
  
}


# with bagging impute ----

lasso_specs_with_bagging_impute <- function(obj){
  
  set.seed(1)
  
  # Create the tune grid
  obj$log_grid <- dials::grid_regular(
    dials::penalty(),
    levels = 10
  )
  
  # Specify logistic regression model (LASSO)
  obj$log_spec <- parsnip::logistic_reg(mixture = 1, penalty = tune::tune()) |> 
    parsnip::set_engine("glmnet") |> 
    parsnip::set_mode("classification")
  
  # Create recipe for LASSO model
  obj$log_rec <- recipes::recipe(outcome ~ ., data = obj$dt_train) |> 
    recipes::step_normalize(recipes::all_numeric_predictors()) |> 
    recipes::step_filter_missing(recipes::all_predictors(), threshold = 0.1) |> 
    #recipes::step_impute_median(recipes::all_numeric_predictors()) |> 
    #recipes::step_impute_mode(recipes::all_nominal_predictors()) |> 
    recipes::step_nzv(recipes::all_predictors()) |> 
    recipes::step_impute_bag(recipes::all_predictors()) |>
    recipes::step_dummy(recipes::all_nominal_predictors(), one_hot = FALSE) |>
    themis::step_rose(outcome, seed = 1) #|> 
  #recipeselectors::step_select_roc(recipes::all_predictors(),
  #                                 outcome = "outcome",
  #                                 top_p = 10)
  
  
  # Create workflow for LASSO regression
  obj$log_wf <- workflows::workflow() |> 
    workflows::add_recipe(obj$log_rec) |> 
    workflows::add_model(obj$log_spec)
  
  obj
}

rf_specs10_with_bagging_impute <- function(obj){
  
  set.seed(1)
  
  # Specify random forest model
  obj$rf_spec <- parsnip::rand_forest(trees = 1000,
                                      min_n = tune::tune(),
                                      mtry = tune::tune()) |> 
    parsnip::set_engine("ranger", importance = "impurity") |> 
    parsnip::set_mode("classification")
  
  # Create recipe for the random forest model
  obj$rf_rec <- recipes::recipe(outcome ~ ., data = obj$dt_train) |> 
    recipes::step_filter_missing(recipes::all_predictors(), threshold = 0.1) |> 
    #recipes::step_impute_median(recipes::all_numeric_predictors()) |> 
    #recipes::step_impute_mode(recipes::all_nominal_predictors()) |> 
    recipes::step_nzv(recipes::all_predictors()) |> 
    recipes::step_impute_bag(recipes::all_predictors()) |>
    themis::step_rose(outcome, seed = 1) |>
    colino::step_select_forests(recipes::all_predictors(),
                                         trees = 1000,
                                         mtry = round(sqrt(ncol(obj$dt_train |> 
                                                                  dplyr::select(
                                                                    -outcome,
                                                                  )))),
                                         min_n = 0.1,
                                         outcome = "outcome",
                                         top_p = 10)
  
  obj$rf_wf <- workflows::workflow() |> 
    workflows::add_recipe(obj$rf_rec) |> 
    workflows::add_model(obj$rf_spec)
  
  obj
  
}



rf_specs_with_bagging_impute <- function(obj){
  
  set.seed(1)
  
  # Specify random forest model
  obj$rf_spec <- parsnip::rand_forest(trees = 1000,
                                      min_n = tune::tune(),
                                      mtry = tune::tune()) |> 
    parsnip::set_engine("ranger", importance = "impurity") |> 
    parsnip::set_mode("classification")
  
  # Create recipe for the random forest model
  obj$rf_rec <- recipes::recipe(outcome ~ ., data = obj$dt_train) |> 
    recipes::step_filter_missing(recipes::all_predictors(), threshold = 0.1) |> 
    #recipes::step_impute_median(recipes::all_numeric_predictors()) |> 
    #recipes::step_impute_mode(recipes::all_nominal_predictors()) |> 
    recipes::step_nzv(recipes::all_predictors()) |>
    recipes::step_impute_bag(recipes::all_predictors()) |>
    themis::step_rose(outcome, seed = 1) 
  
  obj$rf_wf <- workflows::workflow() |> 
    workflows::add_recipe(obj$rf_rec) |> 
    workflows::add_model(obj$rf_spec)
  
  obj
  
}


dt_specs_with_bagging_impute <- function(obj){
  
  set.seed(1)
  
  # Decision tree ----
  obj$dt_spec <- parsnip::decision_tree(cost_complexity = tune::tune(),
                                        tree_depth = tune::tune(),
                                        min_n = tune::tune()) |> 
    parsnip::set_engine("rpart") |> 
    parsnip::set_mode("classification")
  
  # Create recipe for the random forest model
  obj$rf_rec <- recipes::recipe(outcome ~ ., data = obj$dt_train) |> 
    recipes::step_filter_missing(recipes::all_predictors(), threshold = 0.1) |> 
    #recipes::step_impute_median(recipes::all_numeric_predictors()) |> 
    #recipes::step_impute_mode(recipes::all_nominal_predictors()) |> 
    recipes::step_nzv(recipes::all_predictors()) |> 
    recipes::step_impute_bag(recipes::all_predictors()) |>
    themis::step_rose(outcome, seed = 1) |>
    colino::step_select_forests(recipes::all_predictors(),
                                         trees = 1000,
                                         mtry = round(sqrt(ncol(obj$dt_train |> 
                                                                  dplyr::select(
                                                                    -outcome,
                                                                  )))),
                                         min_n = 0.1,
                                         outcome = "outcome",
                                         top_p = 10)
  
  
  obj$dt_wf <- workflows::workflow() |> 
    workflows::add_model(obj$dt_spec) |> 
    workflows::add_recipe(obj$rf_rec)
  
  obj
  
}

run_lasso <- function(obj){
  
  set.seed(1)
  # Fit LASSO resamples
  obj$log_rs <- tune::tune_grid(
    object = obj$log_wf,
    resamples = obj$folds,
    grid = obj$log_grid,
    control = tune::control_grid(
      save_pred = TRUE,
      allow_par = TRUE,
      verbose = TRUE,
      save_workflow = TRUE
    ),
    metrics = yardstick::metric_set(yardstick::roc_auc,
                                    yardstick::bal_accuracy,
                                    yardstick::ppv)
  )
  
  obj
  
}


run_rf <- function(obj){
  
  set.seed(1)
  
  # Fit RF resamples
  obj$rf_rs <- tune::tune_grid(
    object = obj$rf_wf,
    resamples = obj$folds,
    grid = 10,
    control = tune::control_grid(
      save_pred = TRUE,
      allow_par = TRUE,
      verbose = TRUE,
      save_workflow = TRUE
    ),
    metrics = yardstick::metric_set(yardstick::roc_auc,
                                    yardstick::bal_accuracy,
                                    yardstick::ppv)
  )
  
  obj
  
}





run_dt <- function(obj){
  
  set.seed(1)
  
  obj$dt_rs <- tune::tune_grid(
    object = obj$dt_wf,
    resamples = obj$folds,
    grid = 15,
    control = tune::control_grid(
      save_pred = TRUE,
      allow_par = TRUE,
      verbose = TRUE,
      save_workflow = TRUE
    ),
    metrics = yardstick::metric_set(yardstick::roc_auc,
                                    yardstick::bal_accuracy,
                                    yardstick::ppv)
  )
  
  obj
  
}


select_best_lasso <- function(obj) {
  obj$best_lasso <-tune::select_best(obj$log_rs, metric = "roc_auc")
  obj
}

select_best_rf <- function(obj){
  obj$best_rf <- tune::select_best(obj$rf_rs, metric = "roc_auc")
  obj
}

select_best_dt <- function(obj){
  obj$best_dt <- tune::select_best(obj$dt_rs, metric = "roc_auc")
  obj
}





