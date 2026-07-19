############################################
#50-100km, 1:5PA, LAPI and HEPI, temporal redone (rf 1,2), ndvi 1, mndwi 1, temp 1, 
#you should continue with this one.
# SECTION 0 — GLOBAL VARIABLES & PARAMETERS
#
# PURPOSE:
#   Defines every user-controlled setting for
#   the full SDM pipeline. Edit only this file
#   to change paths, predictors, or parameters.
#   All downstream sections read from these
#   objects — nothing is hardcoded elsewhere.
#
# RUN ORDER: First, before all other sections.
############################################


# ============================================================
# 0.1  RANDOM SEED
# ============================================================

GLOBAL_SEED <- 123L          # Integer seed for full reproducibility
set.seed(GLOBAL_SEED)        # Set immediately so sourcing this file is safe


# ============================================================
# 0.2  INPUT DATA PATHS
# ============================================================

# Directory containing monthly weather raster files (.tif)
# Expected filename pattern: anything_YYYY_MM_anything.tif
weather_dir <- "C:/a PhD/SDM/sdm variables/weather"

# Directory containing topography raster file(s) (.tif)
topography_dir <- "C:/a PhD/SDM/sdm variables/topography"

# Full path to RVF occurrence Excel file
occ_file <- paste0(
  "C:/a PhD/SDM/RVF occurence data/",
  "rvf data by source/revised2025_10_9_d.xlsx"
)

# Directory containing GLW4 livestock density rasters
livestock_dir <- paste0(
  "C:/a PhD/SDM/RVF occurence data/rvf data by source/",
  "Uganda_Aedea_Data/livestock data"
)

# Directory containing annual MODIS land cover rasters (.tif)
lc_dir <- paste0(
  "C:/a PhD/SDM/RVF occurence data/rvf data by source/",
  "Uganda_Aedea_Data/landcover"
)


# ============================================================
# 0.3  OUTPUT DIRECTORY
# ============================================================

# Root output directory — all results written under here
output_dir <- paste0(
  "Z:/home/sdm/sdm, kde/",
  "SDM_v2_fullpipeline with LWI 50km, 1.5pa, (rf 1,2), ndvi 1, mndwi 1, temp 1, wt high priority curve (2026.7.18)"
)

# Sub-directory for model-specific results
results_dir <- file.path(output_dir, "model_results")



# ============================================================
# 0.4  CANDIDATE VARIABLES
#      (extraction target — NOT the final modelling list)
#
#  predictor_cols is built later in section 2.1b after
#  diagnostics. candidate_variables is the full set
#  extracted in sections 1.5 and 1.7.
#
#  EDIT (DLNM retired → direct lags):
#    - Anomaly features removed (precip_anomaly,
#      ndvi_anomaly, mndwi_anomaly).
#    - Discrete lags now used for precip, NDVI, MNDWI,
#      and tmin_c (lag1-3 each), matching the lag names
#      produced by .get_lag_raster() in section 1.1.
#    - Duplicate land-cover entries removed.
#    - Raw current-month climate retained as lag 0.
#
#  NOTE: ANOMALY_VARS in 0.5 is intentionally left in
#  place — it still builds clim_means, which is the
#  ingredient store used to construct lag rasters.
# ============================================================

candidate_variables <- c(
  
  # ── Topographic (static) ─────────────────────────────────
  "slope_deg",               # Slope in degrees — computed from DEM
  "elevation_m",             # Elevation (m) — reference only
  "aspect_deg",              # Aspect in degrees — computed from DEM
  
  # ── Raw climate (monthly, year-specific) — lag 0 ─────────
  "tmin_c",                  # Minimum temperature (°C)
  "tmean_c",                 # Mean temperature (°C)
  "precip_mm",               # Precipitation (mm)
  "NDVI",                    # Normalised Difference Vegetation Index
  "MNDWI",                   # Modified Normalised Difference Water Index
  
  # ── Precipitation lags ───────────────────────────────────
  "precip_lag1",             # Precipitation 1 month prior
  "precip_lag2",             # Precipitation 2 months prior
  "precip_lag3",             # Precipitation 3 months prior
  
  # ── NDVI lags ────────────────────────────────────────────
  "ndvi_lag1",               # NDVI 1 month prior
  "ndvi_lag2",               # NDVI 2 months prior
  "ndvi_lag3",               # NDVI 3 months prior
  
  # ── MNDWI lags ───────────────────────────────────────────
  "mndwi_lag1",              # MNDWI 1 month prior
  "mndwi_lag2",              # MNDWI 2 months prior
  "mndwi_lag3",              # MNDWI 3 months prior
  
  # ── Minimum temperature lags ─────────────────────────────
  "tmin_c_lag1",             # Minimum temperature 1 month prior
  "tmin_c_lag2",             # Minimum temperature 2 months prior
  "tmin_c_lag3",             # Minimum temperature 3 months prior
  
  # ── Livestock ────────────────────────────────────────────
  "ruminant_density",        # Cattle + goats + sheep (head/km²)
  
  # ── Land cover proportions (MODIS IGBP) ──────────────────
  "lc_evergreen_broadleaf_forest",   # IGBP class 2
  "lc_closed_shrubland",             # IGBP class 6
  "lc_open_shrubland",               # IGBP class 7
  "lc_woody_savanna",                # IGBP class 8
  "lc_savanna",                      # IGBP class 9
  "lc_grassland",                    # IGBP class 10
  "lc_permanent_wetland",            # IGBP class 11
  "lc_cropland",                     # IGBP class 12
  "lc_urban",                        # IGBP class 13
  "lc_cropland_natural_mosaic",      # IGBP class 14
  "lc_water_bodies"                  # IGBP class 17
)




# ============================================================
# 0.5  ANOMALY AND LAG VARIABLE DEFINITIONS
# ============================================================

# Variables for which climatological means are computed and
# used to derive anomaly features
ANOMALY_VARS <- c("precip_mm", "NDVI", "MNDWI")

# Variables for which lag 1, 2, and 3 month rasters are built
LAG_VARS <- c("precip", "MNDWI", "NDVI", "tmin_c")


# ============================================================
# 0.6  PSEUDO-ABSENCE PARAMETERS
# ============================================================

PA_MIN_DIST_M  <- 50000L    # Min distance from nearest presence (50 km)
PA_MAX_DIST_M  <- 100000L   # Max distance from nearest presence (100 km)
PA_THIN_DIST_M <- 5000L     # Min distance between any two PAs after thinning (5 km)
PA_SAFETY_MULT <- 500       # Oversample multiplier to survive distance filter
PA_RATIO       <- 5L        # Target presence-to-absence ratio (1:5)
UTM_CRS        <- 32636L    # EPSG code for WGS84 / UTM zone 36N (Uganda)


# ============================================================
# 0.7  SPATIAL CROSS-VALIDATION PARAMETERS
# ============================================================

N_CV_FOLDS      <- 5L       # Number of spatial CV folds
CV_BLOCK_SIZE_M <- 10000L   # Spatial block size in metres (10 km)


# ============================================================
# 0.8  TEMPORAL SPLIT DATES
# ============================================================

TRAIN_END_DATE  <- "2023-06-30"   # Last date included in training period
TEST_START_DATE <- "2023-07-01"   # First date in temporal test period


# ============================================================
# 0.9  RISK AND SEASON PARAMETERS
# ============================================================

# Suitability threshold above which a pixel is considered at risk
RISK_THRESHOLD <- 0.6

# Uganda wet season calendar months (integer)
WET_MONTHS <- c(3L, 4L, 5L, 10L, 11L)      # Mar–May, Oct–Nov

# Uganda dry season calendar months (integer)
DRY_MONTHS <- c(1L, 2L, 6L, 7L, 8L, 12L)  # Jan–Feb, Jun–Aug, Dec


# ============================================================
# 0.10  LAND COVER ATTRIBUTION YEARS
# ============================================================

LC_ATTR_YEAR_A <- "2013"   # Baseline year for LC attribution
LC_ATTR_YEAR_B <- "2024"   # Comparison year for LC attribution


# ============================================================
# 0.11  IGBP LAND COVER CLASS MAP
#       Maps integer IGBP codes to lc_ column names.
#       Used in section 1.3 and downstream sections.
# ============================================================

IGBP_CLASS_MAP <- c(
  "2"  = "lc_evergreen_broadleaf_forest",
  "6"  = "lc_closed_shrubland",
  "7"  = "lc_open_shrubland",
  "8"  = "lc_woody_savanna",
  "9"  = "lc_savanna",
  "10" = "lc_grassland",
  "11" = "lc_permanent_wetland",
  "12" = "lc_cropland",
  "13" = "lc_urban",
  "14" = "lc_cropland_natural_mosaic",
  "17" = "lc_water_bodies"
)

# Ordered vector of lc_ column names used in extraction loops
RVF_CLASS_NAMES <- unname(IGBP_CLASS_MAP)


# ============================================================
# 0.12  VALIDATION
#       Check all input paths before any section runs.
#       Stops with a clear message if anything is missing.
# ============================================================

cat("===================================================\n")
cat("SECTION 0 — VALIDATING INPUT PATHS\n")
cat("===================================================\n\n")

# Named list of directories to check
dir_paths <- list(
  weather    = weather_dir,
  topography = topography_dir,
  livestock  = livestock_dir,
  landcover  = lc_dir
)

all_ok <- TRUE   # Track overall pass/fail

# Check each directory
for (path_name in names(dir_paths)) {
  path_val <- dir_paths[[path_name]]
  if (dir.exists(path_val)) {
    cat(sprintf("  OK      %s\n        -> %s\n", path_name, path_val))
  } else {
    cat(sprintf("  MISSING %s\n        -> %s\n", path_name, path_val))
    all_ok <- FALSE
  }
}

# Check occurrence file separately (it is a file, not a directory)
if (file.exists(occ_file)) {
  cat(sprintf("  OK      occurrence file\n        -> %s\n", occ_file))
} else {
  cat(sprintf("  MISSING occurrence file\n        -> %s\n", occ_file))
  all_ok <- FALSE
}

# Stop pipeline if any path is missing — prevents cryptic errors later
if (!all_ok) {
  stop(paste0(
    "\nOne or more input paths are missing.\n",
    "Correct the paths in section_0_variables.R before continuing."
  ))
}

cat("\nAll input paths validated.\n\n")


# ============================================================
# 0.13  SUMMARY PRINTOUT
# ============================================================

cat("===================================================\n")
cat("SECTION 0 COMPLETE — GLOBAL PARAMETERS SET\n")
cat("===================================================\n\n")

cat(sprintf("Output directory   : %s\n", output_dir))
cat(sprintf("Results directory  : %s\n", results_dir))
cat(sprintf("Random seed        : %d\n", GLOBAL_SEED))
cat(sprintf("CV folds           : %d\n", N_CV_FOLDS))
cat(sprintf("CV block size      : %d m\n", CV_BLOCK_SIZE_M))
cat(sprintf("PA distance range  : %d – %d m\n", PA_MIN_DIST_M, PA_MAX_DIST_M))
cat(sprintf("PA thinning dist   : %d m\n", PA_THIN_DIST_M))
cat(sprintf("PA ratio           : 1:%d\n", PA_RATIO))
cat(sprintf("Risk threshold     : %.2f\n", RISK_THRESHOLD))
cat(sprintf("LC attribution     : %s vs %s\n", LC_ATTR_YEAR_A, LC_ATTR_YEAR_B))
cat(sprintf("Train end date     : %s\n", TRAIN_END_DATE))
cat(sprintf("Test start date    : %s\n", TEST_START_DATE))
cat(sprintf("Wet months         : %s\n",
            paste(month.name[WET_MONTHS], collapse = ", ")))
cat(sprintf("Dry months         : %s\n",
            paste(month.name[DRY_MONTHS], collapse = ", ")))
cat(sprintf("Candidate vars     : %d\n", length(candidate_variables)))
cat(sprintf("Anomaly vars       : %s\n", paste(ANOMALY_VARS, collapse = ", ")))
cat(sprintf("Lag vars           : %s\n", paste(LAG_VARS, collapse = ", ")))
cat(sprintf("IGBP classes       : %d\n", length(IGBP_CLASS_MAP)))

cat("\nProceed to section_0_1_directory_setup.R\n\n")





############################################
# SECTION 0.1 — DIRECTORY SETUP
#
# PURPOSE:
#   Creates the full output directory tree
#   and initialises the pipeline log file.
#   Safe to re-run — existing directories
#   are not overwritten.
#
# REQUIRES: section_0_variables.R
############################################

cat("===================================================\n")
cat("SECTION 0.1 — DIRECTORY SETUP\n")
cat("===================================================\n\n")

# ── Guard: confirm section 0 has been run ─────────────────────────────────────
if (!exists("output_dir") || !exists("results_dir")) {
  stop("output_dir or results_dir not found. Run section_0_variables.R first.")
}


# ============================================================
# 0.1.1  DEFINE FULL DIRECTORY TREE
# ============================================================

# Named list of all directories to create.
# Names are used only for the confirmation printout.
dir_tree <- list(
  
  # Root output directory
  root          = output_dir,
  
  # Model artefacts (trained model objects, hyperparameter CSVs)
  models        = file.path(output_dir, "models"),
  
  # Pre-modelling diagnostic outputs (correlation, VIF, Cohen's d)
  diagnostics   = file.path(output_dir, "diagnostics"),
  
  # Feature selection outputs (locked predictor_cols, feature_labels)
  feat_select   = file.path(output_dir, "feature_selection"),
  
  # Validation outputs (CV results, temporal validation, KDE comparison)
  validation    = file.path(output_dir, "validation"),
  
  # Spatial raster outputs (suitability maps, uncertainty, attribution)
  maps          = file.path(output_dir, "maps"),
  
  # Tabular outputs (CSVs for manuscript tables)
  tables        = file.path(output_dir, "tables"),
  
  # Main manuscript figures
  figures       = file.path(output_dir, "figures"),
  
  # Supplementary figures (PDP, ICE, SHAP, monthly maps)
  supp_figs     = file.path(output_dir, "figures", "supplementary"),
  
  # Final deliverable files (HTML, Excel, formatted outputs)
  outputs       = file.path(output_dir, "outputs"),
  
  # Pipeline log files
  logs          = file.path(output_dir, "logs"),
  
  # model_results sub-directory (legacy compatibility)
  results       = results_dir
)


# ============================================================
# 0.1.2  CREATE ALL DIRECTORIES
# ============================================================

for (dir_name in names(dir_tree)) {
  
  dir_path <- dir_tree[[dir_name]]   # Full path for this directory
  
  if (!dir.exists(dir_path)) {
    # Create directory including any missing parent directories
    dir.create(dir_path, recursive = TRUE, showWarnings = FALSE)
    cat(sprintf("  CREATED  %-14s -> %s\n", dir_name, dir_path))
  } else {
    # Directory already exists — safe to continue
    cat(sprintf("  EXISTS   %-14s -> %s\n", dir_name, dir_path))
  }
}

cat("\n")


# ============================================================
# 0.1.3  MAKE DIRECTORY PATHS AVAILABLE AS NAMED OBJECTS
#         So downstream sections can reference e.g. dir_models
#         instead of file.path(output_dir, "models")
# ============================================================

dir_models      <- dir_tree[["models"]]        # Trained model RDS files
dir_diagnostics <- dir_tree[["diagnostics"]]   # VIF, correlation, Cohen's d
dir_feat_select <- dir_tree[["feat_select"]]   # Feature selection outputs
dir_validation  <- dir_tree[["validation"]]    # CV and temporal validation
dir_maps        <- dir_tree[["maps"]]          # Raster map outputs
dir_tables      <- dir_tree[["tables"]]        # CSV table outputs
dir_figures     <- dir_tree[["figures"]]       # Main figures
dir_supp_figs   <- dir_tree[["supp_figs"]]     # Supplementary figures
dir_outputs     <- dir_tree[["outputs"]]       # Final deliverables
dir_logs        <- dir_tree[["logs"]]          # Log files


# ============================================================
# 0.1.4  INITIALISE LOG FILE
# ============================================================

# Log file path — timestamped so multiple runs do not overwrite each other
log_timestamp <- format(Sys.time(), "%Y%m%d_%H%M%S")   # e.g. 20250403_142305
log_file_path <- file.path(
  dir_logs,
  sprintf("pipeline_log_%s.txt", log_timestamp)
)

# Write opening header to log file
writeLines(
  c(
    "===================================================",
    "RVF SDM PIPELINE LOG",
    sprintf("Started : %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
    sprintf("Output  : %s", output_dir),
    sprintf("Seed    : %d", GLOBAL_SEED),
    "==================================================="
  ),
  con = log_file_path   # Creates the file on first write
)

cat(sprintf("Log file initialised:\n  %s\n\n", log_file_path))

# Helper function: append a timestamped message to the log file.
# Used throughout the pipeline — call .log("message") in any section.
.log <- function(msg) {
  timestamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")   # Current time
  line      <- sprintf("[%s]  %s", timestamp, msg)         # Formatted line
  cat(line, file = log_file_path, append = TRUE, sep = "\n")  # Append to file
}

# Log that directory setup completed
.log("Section 0.1 complete — directory tree created")


# ============================================================
# 0.1.5  VERIFY WRITE ACCESS
#         Confirms R can actually write to the output directory
#         before any long computation begins.
# ============================================================

# Write and immediately remove a test file
test_file <- file.path(output_dir, ".write_test")

tryCatch({
  writeLines("write_test", con = test_file)   # Attempt to write
  file.remove(test_file)                       # Clean up test file
  cat("Write access confirmed for output_dir.\n\n")
}, error = function(e) {
  stop(sprintf(
    "Cannot write to output_dir:\n  %s\nError: %s\nCheck permissions.",
    output_dir, e$message
  ))
})


# ============================================================
# 0.1.6  SUMMARY
# ============================================================

cat("===================================================\n")
cat("SECTION 0.1 COMPLETE — DIRECTORY TREE READY\n")
cat("===================================================\n\n")

cat(sprintf("%-20s %s\n", "models:",     dir_models))
cat(sprintf("%-20s %s\n", "diagnostics:", dir_diagnostics))
cat(sprintf("%-20s %s\n", "feat_select:", dir_feat_select))
cat(sprintf("%-20s %s\n", "validation:", dir_validation))
cat(sprintf("%-20s %s\n", "maps:",       dir_maps))
cat(sprintf("%-20s %s\n", "tables:",     dir_tables))
cat(sprintf("%-20s %s\n", "figures:",    dir_figures))
cat(sprintf("%-20s %s\n", "supp_figs:",  dir_supp_figs))
cat(sprintf("%-20s %s\n", "outputs:",    dir_outputs))
cat(sprintf("%-20s %s\n", "logs:",       dir_logs))

cat("\nProceed to section_0_2_dependencies.R\n\n")




############################################
# SECTION 0.2 — DEPENDENCIES
#
# PURPOSE:
#   Installs any missing packages and loads
#   all packages required by the full pipeline.
#   Detaches maxnet if present.
#   Configures parallel processing.
#
# REQUIRES: section_0_variables.R
#           section_0_1_directory_setup.R
############################################

cat("===================================================\n")
cat("SECTION 0.2 — LOADING DEPENDENCIES\n")
cat("===================================================\n\n")

# ── Guard ─────────────────────────────────────────────────────────────────────
if (!exists("GLOBAL_SEED")) {
  stop("GLOBAL_SEED not found. Run section_0_variables.R first.")
}
if (!exists(".log")) {
  # Define a silent fallback if log helper not yet created
  .log <- function(msg) invisible(NULL)
}




# ============================================================
# 0.2.1  DEFINE REQUIRED PACKAGES
#
# EDIT: 'dlnm' removed — DLNM lag-weighting retired.
#       Lags are now used directly as features.
# ============================================================

required_packages <- c(
  
  # ── Spatial data handling ───────────────────────────────
  "terra",          # All raster read / write / extract / resample operations
  "sf",             # Vector spatial data — points, polygons, CRS transforms
  
  # ── Occurrence data ─────────────────────────────────────
  "spThin",         # Spatial thinning of occurrence points
  "readxl",         # Read occurrence data from Excel files
  
  # ── Data manipulation ───────────────────────────────────
  "dplyr",          # Data frame manipulation (filter, select, mutate, group_by)
  "tidyr",          # Data reshaping (pivot_longer, pivot_wider)
  "purrr",          # Functional programming (map, reduce)
  
  # ── Visualisation ───────────────────────────────────────
  "ggplot2",        # Grammar of graphics — all static plots
  "corrplot",       # Correlation matrix heatmaps
  "gridExtra",      # Arrange multiple ggplot panels
  "RColorBrewer",   # Colour palettes for maps and plots
  "plotly",         # Interactive HTML plots
  "htmlwidgets",    # Save plotly objects as standalone HTML
  "scales",         # Axis formatting helpers (comma, percent)
  "viridis",        # Perceptually uniform colour scales
  
  # ── Spatial cross-validation ────────────────────────────
  "blockCV",        # Spatial blocking for CV fold creation
  
  # ── Machine learning models ─────────────────────────────
  "randomForest",   # Random Forest
  "xgboost",        # Extreme Gradient Boosting
  "gbm",            # Gradient Boosted Machines (BRT fallback)
  "dismo",          # gbm.step for BRT with automatic tree number selection
  
  # ── Hyperparameter optimisation ─────────────────────────
  "rBayesianOptimization",   # Bayesian optimisation for all three models
  
  # ── Model evaluation ────────────────────────────────────
  "pROC",           # ROC curve and AUC computation
  "MLmetrics",      # F1, precision, recall, accuracy
  
  # ── Variable importance and interpretation ──────────────
  "vip",            # Variable importance plots
  "pdp",            # Partial dependence plots and ICE curves
  "fastshap",       # Fast SHAP value computation
  
  # ── Multicollinearity diagnostics ───────────────────────
  "car",            # VIF (Variance Inflation Factor) computation
  
  # ── Parallel processing ──────────────────────────────────
  "doParallel",     # Parallel backend for model training loops
  
  # ── Administrative boundaries ───────────────────────────
  "geodata",        # Download GADM administrative boundaries
  
  # ── Excel export ─────────────────────────────────────────
  "writexl"         # Write Excel workbooks without Java dependency
)




# ============================================================
# 0.2.2  INSTALL MISSING PACKAGES
# ============================================================

# Identify which required packages are not yet installed
already_installed <- rownames(installed.packages())   # All installed packages
missing_packages  <- required_packages[
  !required_packages %in% already_installed           # Set difference
]

if (length(missing_packages) > 0L) {
  cat(sprintf(
    "Installing %d missing package(s):\n  %s\n\n",
    length(missing_packages),
    paste(missing_packages, collapse = ", ")
  ))
  # Install from CRAN with all dependencies
  install.packages(missing_packages, dependencies = TRUE)
} else {
  cat("All required packages already installed.\n\n")
}


# ============================================================
# 0.2.3  LOAD ALL PACKAGES INDIVIDUALLY
#         Loading one at a time so a failure names the
#         exact package that caused the problem.
# ============================================================

cat("Loading packages...\n")

load_errors <- character(0)   # Accumulate any load failures

for (pkg in required_packages) {
  result <- tryCatch({
    library(pkg, character.only = TRUE, quietly = TRUE)   # Load package
    TRUE   # Signal success
  }, error = function(e) {
    FALSE  # Signal failure
  })
  
  if (!result) {
    # Record failure — do not stop yet so all failures are reported together
    load_errors <- c(load_errors, pkg)
    cat(sprintf("  FAILED  : %s\n", pkg))
  } else {
    cat(sprintf("  loaded  : %s\n", pkg))
  }
}

cat("\n")

# Stop if any package failed to load
if (length(load_errors) > 0L) {
  stop(sprintf(
    "The following package(s) failed to load:\n  %s\n",
    paste(load_errors, collapse = ", ")
  ))
}

cat("All packages loaded successfully.\n\n")


# ============================================================
# 0.2.4  EXPLICITLY EXCLUDE MAXENT
#         Guards against maxnet being loaded by a dependency
#         or previous session and contaminating predictions.
# ============================================================

loaded_now <- .packages()   # Names of all currently loaded packages

if ("maxnet" %in% loaded_now) {
  # Detach maxnet if it somehow loaded
  tryCatch(
    detach("package:maxnet", unload = TRUE, character.only = TRUE),
    error = function(e) NULL   # Ignore error if detach fails
  )
  cat("WARNING: maxnet was loaded and has been detached.\n")
  cat("MaxEnt is excluded from this pipeline.\n\n")
} else {
  cat("Confirmed: maxnet is NOT loaded.\n")
  cat("Models in use: RF, XGBoost, BRT, Ensemble.\n\n")
}


# ============================================================
# 0.2.5  SET GLOBAL SEED (again, after package loading
#         in case any package reset the RNG state)
# ============================================================

set.seed(GLOBAL_SEED)   # Re-set after all packages are loaded
cat(sprintf("Random seed set: %d\n\n", GLOBAL_SEED))


# ============================================================
# 0.2.6  PARALLEL PROCESSING CONFIGURATION
# ============================================================

# Detect available cores — leave one free for the OS
n_cores <- max(1L, parallel::detectCores(logical = TRUE) - 1L)

cat(sprintf("CPU cores available for parallel processing: %d\n\n", n_cores))


# ============================================================
# 0.2.7  DEFINE GLOBAL HELPER FUNCTIONS
#         Small utility functions used across multiple sections.
# ============================================================

# Safe numeric extractor — returns NA_real_ if column absent in data frame
# Arguments:
#   df  : data frame (typically a terra::extract() result)
#   col : column name to extract (character)
.safe_val <- function(df, col) {
  if (col %in% names(df)) as.numeric(df[1L, col]) else NA_real_
}

# Safe year parser — extracts first 4-digit year from a filename string.
# Returns NA_integer_ when no valid year is found.
# Arguments:
#   fnames : character vector of file names or full paths
.parse_year <- function(fnames) {
  # Replace the entire string with the captured 4-digit year, or NA
  yr_str <- gsub("^.*?([12][0-9]{3}).*$", "\\1", basename(fnames))
  yr_int <- suppressWarnings(as.integer(yr_str))
  # Reject years outside plausible MODIS / climate data range
  yr_int[is.na(yr_int) | yr_int < 2000L | yr_int > 2030L] <- NA_integer_
  yr_int
}

# Safe raster resample with CRS check.
# Reprojects r to match ref CRS before resampling if they differ.
# Returns NULL on failure so callers can handle gracefully.
# Arguments:
#   r      : SpatRaster to resample
#   ref    : reference SpatRaster defining the target grid
#   method : resampling method passed to terra::resample()
#   label  : short label for warning messages
.safe_resample <- function(r, ref, method = "bilinear", label = "") {
  tryCatch({
    if (!terra::same.crs(r, ref)) {
      r <- terra::project(r, terra::crs(ref), method = method)
    }
    terra::resample(r, ref, method = method)
  }, error = function(e) {
    warning(sprintf(".safe_resample failed%s: %s",
                    if (nchar(label) > 0) paste0(" (", label, ")") else "",
                    e$message))
    NULL
  })
}

# Check if a SpatRaster is entirely NA.
# Returns TRUE if all values are NA, FALSE otherwise.
# Arguments:
#   r     : SpatRaster to check
#   label : short label for warning messages
.all_na <- function(r, label = "") {
  vals <- terra::values(r, mat = FALSE)
  result <- all(is.na(vals))
  if (result && nchar(label) > 0L) {
    warning(sprintf("All-NA raster detected: %s", label))
  }
  result
}

cat("Global helper functions defined:\n")
cat("  .safe_val()      — safe column extractor from data frames\n")
cat("  .parse_year()    — year parser from filenames\n")
cat("  .safe_resample() — CRS-aware raster resampling\n")
cat("  .all_na()        — all-NA raster check\n\n")

.log("Section 0.2 complete — all packages loaded, helpers defined")


# ============================================================
# 0.2.8  SUMMARY
# ============================================================

cat("===================================================\n")
cat("SECTION 0.2 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("Packages loaded    : %d\n", length(required_packages)))
cat(sprintf("Parallel cores     : %d\n", n_cores))
cat(sprintf("MaxEnt excluded    : %s\n",
            if (!"maxnet" %in% .packages()) "YES" else "NO — CHECK!"))
cat("\nProceed to section_1_0_occurrence_loading.R\n\n")



############################################
# SECTION 1.0 — OCCURRENCE DATA LOADING
#
# PURPOSE:
#   Loads RVF occurrence records from Excel,
#   validates coordinates and temporal fields,
#   removes duplicates, applies 1km spatial
#   thinning, and stores the cleaned dataset
#   as presence_data.
#
# REQUIRES:
#   section_0_variables.R
#   section_0_1_directory_setup.R
#   section_0_2_dependencies.R
#
# PRODUCES:
#   presence_data        — cleaned sf-ready data frame
#   thinning_report.csv  — written to dir_diagnostics
############################################

cat("===================================================\n")
cat("SECTION 1.0 — OCCURRENCE DATA LOADING\n")
cat("===================================================\n\n")


# ── Guard: confirm upstream objects exist ─────────────────────────────────────

required_objects <- c(
  "occ_file",          # Path to occurrence Excel file
  "dir_diagnostics",   # Output path for diagnostic CSVs
  "GLOBAL_SEED",       # Random seed
  ".log"               # Log helper function
)

missing_obj <- required_objects[!sapply(required_objects, exists)]

if (length(missing_obj) > 0L) {
  stop(paste0(
    "Missing required objects:\n",
    paste0("  - ", missing_obj, collapse = "\n"),
    "\nRun sections 0, 0.1, and 0.2 first."
  ))
}

# Confirm occurrence file exists on disk
if (!file.exists(occ_file)) {
  stop(sprintf(
    "Occurrence file not found:\n  %s\nCheck occ_file path in section_0_variables.R",
    occ_file
  ))
}


# ============================================================
# 1.0.1  MONTH LOOKUP TABLE
#         Maps every expected month string variant to an
#         integer 1–12. Handles full names, abbreviations,
#         numeric strings, and known typos.
# ============================================================

month_lookup <- c(
  # Full names
  "january"=1L, "february"=2L, "march"=3L, "april"=4L,
  "may"=5L, "june"=6L, "july"=7L, "august"=8L,
  "september"=9L, "october"=10L, "november"=11L, "december"=12L,
  # Three-letter abbreviations
  "jan"=1L, "feb"=2L, "mar"=3L, "apr"=4L,
  "jun"=6L, "jul"=7L, "aug"=8L,
  "sep"=9L, "oct"=10L, "nov"=11L, "dec"=12L,
  # Alternative abbreviations
  "sept"=9L,
  # Numeric strings "1" through "12"
  "1"=1L,  "2"=2L,  "3"=3L,  "4"=4L,
  "5"=5L,  "6"=6L,  "7"=7L,  "8"=8L,
  "9"=9L, "10"=10L, "11"=11L, "12"=12L,
  # Known typos found in occurrence datasets
  "decemver"=12L, "januray"=1L, "feburary"=2L,
  "marh"=3L, "apirl"=4L, "augst"=8L, "septembar"=9L
)


# ============================================================
# 1.0.2  LOAD RAW OCCURRENCE DATA
# ============================================================

cat("Loading occurrence data from:\n  ", occ_file, "\n\n")

raw_occ <- tryCatch(
  readxl::read_excel(occ_file),   # Read all sheets' first sheet by default
  error = function(e) stop(sprintf(
    "Failed to read occurrence file:\n  %s\nError: %s",
    occ_file, e$message
  ))
)

cat(sprintf("Raw records loaded: %d rows, %d columns\n\n",
            nrow(raw_occ), ncol(raw_occ)))

# Print available column names to help diagnose naming issues
cat("Column names in file:\n")

cat(paste0("  ", names(raw_occ), collapse = "\n"), "\n\n")


# ============================================================
# 1.0.3  DETECT AND STANDARDISE REQUIRED COLUMNS
#         Flexible matching so minor naming variations
#         (e.g. "Longitude", "LONG", "lon") still work.
# ============================================================

col_names_lower <- tolower(names(raw_occ))   # Lowercase copy for matching

# Helper: find first column whose lowercase name matches any pattern
.find_col <- function(patterns, col_names_lower, raw_names) {
  for (pat in patterns) {
    idx <- which(grepl(pat, col_names_lower, fixed = TRUE))
    if (length(idx) > 0L) return(raw_names[idx[1L]])
  }
  return(NULL)   # Return NULL if no match found
}

# Find longitude column
lon_col <- .find_col(c("longitude", "long", "lon", "x"), col_names_lower, names(raw_occ))
# Find latitude column
lat_col <- .find_col(c("latitude",  "lat",  "y"),         col_names_lower, names(raw_occ))
# Find year column
yr_col  <- .find_col(c("year", "yr"),                      col_names_lower, names(raw_occ))
# Find month column
mn_col  <- .find_col(c("month", "mon", "mn"),              col_names_lower, names(raw_occ))

# Report what was found
cat("Column mapping:\n")
cat(sprintf("  longitude -> %s\n", if (is.null(lon_col)) "NOT FOUND" else lon_col))
cat(sprintf("  latitude  -> %s\n", if (is.null(lat_col)) "NOT FOUND" else lat_col))
cat(sprintf("  year      -> %s\n", if (is.null(yr_col))  "NOT FOUND" else yr_col))
cat(sprintf("  month     -> %s\n", if (is.null(mn_col))  "NOT FOUND" else mn_col))
cat("\n")

# Stop if any required column is missing
missing_cols <- c(
  if (is.null(lon_col)) "longitude" else NULL,
  if (is.null(lat_col)) "latitude"  else NULL,
  if (is.null(yr_col))  "year"      else NULL,
  if (is.null(mn_col))  "month"     else NULL
)

if (length(missing_cols) > 0L) {
  stop(paste0(
    "Could not find the following required columns in the occurrence file:\n",
    paste0("  - ", missing_cols, collapse = "\n"),
    "\nAvailable columns: ", paste(names(raw_occ), collapse = ", ")
  ))
}

# Subset and rename to standard names
occ_std <- data.frame(
  lon   = as.numeric(raw_occ[[lon_col]]),   # Longitude — force numeric
  lat   = as.numeric(raw_occ[[lat_col]]),   # Latitude  — force numeric
  year  = as.integer(raw_occ[[yr_col]]),    # Year      — force integer
  month = as.character(raw_occ[[mn_col]]),  # Month     — keep as character for flexible parsing
  stringsAsFactors = FALSE
)

cat(sprintf("Standardised to 4 columns: lon, lat, year, month\n"))
cat(sprintf("Records before cleaning: %d\n\n", nrow(occ_std)))


# ============================================================
# 1.0.4  REMOVE RECORDS WITH MISSING COORDINATES OR YEAR
# ============================================================

n_before <- nrow(occ_std)

# Flag rows missing coordinates or year
missing_coord <- is.na(occ_std$lon) | is.na(occ_std$lat)
missing_year  <- is.na(occ_std$year)

occ_std <- occ_std[!missing_coord & !missing_year, ]

n_removed_missing <- n_before - nrow(occ_std)
cat(sprintf("Removed %d record(s) with missing coordinates or year.\n",
            n_removed_missing))
cat(sprintf("Remaining: %d\n\n", nrow(occ_std)))


# ============================================================
# 1.0.5  VALIDATE COORDINATE RANGES
#         Uganda bounding box approximately:
#         lon 29.5 – 35.1 E,  lat -1.5 – 4.2 N
#         A generous buffer is applied to avoid discarding
#         legitimate border records.
# ============================================================

LON_MIN <- 28.0;  LON_MAX <- 36.0   # Generous Uganda longitude bounds
LAT_MIN <- -2.5;  LAT_MAX <-  5.0   # Generous Uganda latitude bounds

coord_out_of_range <- (occ_std$lon < LON_MIN | occ_std$lon > LON_MAX |
                         occ_std$lat < LAT_MIN | occ_std$lat > LAT_MAX)

n_coord_flagged <- sum(coord_out_of_range)

if (n_coord_flagged > 0L) {
  cat(sprintf(
    "WARNING: %d record(s) have coordinates outside the expected Uganda range.\n",
    n_coord_flagged
  ))
  cat("These records will be REMOVED. Out-of-range records:\n")
  print(occ_std[coord_out_of_range, ])   # Print flagged records for inspection
  occ_std <- occ_std[!coord_out_of_range, ]
  cat(sprintf("Remaining after coordinate filter: %d\n\n", nrow(occ_std)))
} else {
  cat("All coordinates within expected Uganda range.\n\n")
}


# ============================================================
# 1.0.6  VALIDATE YEAR RANGE
#         Accept only records within the climate data range.
# ============================================================

YEAR_MIN <- 2000L;  YEAR_MAX <- 2025L   # Plausible year range

year_out_of_range <- (occ_std$year < YEAR_MIN | occ_std$year > YEAR_MAX)
n_year_flagged    <- sum(year_out_of_range)

if (n_year_flagged > 0L) {
  cat(sprintf(
    "WARNING: %d record(s) have year outside %d–%d — removed.\n",
    n_year_flagged, YEAR_MIN, YEAR_MAX
  ))
  occ_std <- occ_std[!year_out_of_range, ]
  cat(sprintf("Remaining after year filter: %d\n\n", nrow(occ_std)))
} else {
  cat(sprintf("All year values within %d–%d.\n\n", YEAR_MIN, YEAR_MAX))
}


# ============================================================
# 1.0.7  PARSE MONTH STRINGS TO INTEGER month_num
# ============================================================

# Clean month strings: lowercase, strip punctuation and whitespace
occ_std$month_clean <- tolower(
  trimws(gsub("[[:punct:]]", "", as.character(occ_std$month)))
)

# Map cleaned strings to integers using month_lookup
occ_std$month_num <- as.integer(month_lookup[occ_std$month_clean])

# Report unrecognised month strings BEFORE removing them
unrecognised_months <- unique(
  occ_std$month_clean[is.na(occ_std$month_num)]
)

if (length(unrecognised_months) > 0L) {
  cat(sprintf(
    "WARNING: %d unrecognised month string(s) — these records will be removed:\n",
    length(unrecognised_months)
  ))
  for (s in unrecognised_months) cat(sprintf("  '%s'\n", s))
  cat("\n")
}

# Remove records with unparseable month
n_before_month <- nrow(occ_std)
occ_std        <- occ_std[!is.na(occ_std$month_num), ]
n_removed_month <- n_before_month - nrow(occ_std)

cat(sprintf("Removed %d record(s) with unparseable month strings.\n",
            n_removed_month))

# Validate month_num values are strictly 1–12
month_invalid <- occ_std$month_num < 1L | occ_std$month_num > 12L
if (any(month_invalid)) {
  cat(sprintf("Removing %d record(s) with month_num outside 1–12.\n",
              sum(month_invalid)))
  occ_std <- occ_std[!month_invalid, ]
}

cat(sprintf("Remaining after month parsing: %d\n\n", nrow(occ_std)))

# Drop temporary cleaning column
occ_std$month_clean <- NULL


# ============================================================
# 1.0.8  REMOVE EXACT DUPLICATE RECORDS
#         A duplicate is defined as identical lon, lat, year,
#         and month_num — same location same month same year.
# ============================================================

n_before_dedup <- nrow(occ_std)

# Create a deduplication key combining all four fields
dedup_key <- paste(
  round(occ_std$lon, 5),   # Round to ~1m precision to catch near-duplicates
  round(occ_std$lat, 5),
  occ_std$year,
  occ_std$month_num,
  sep = "_"
)

# Keep only first occurrence of each unique key
occ_std <- occ_std[!duplicated(dedup_key), ]

n_removed_dedup <- n_before_dedup - nrow(occ_std)
cat(sprintf("Removed %d exact duplicate record(s).\n", n_removed_dedup))
cat(sprintf("Remaining after deduplication: %d\n\n", nrow(occ_std)))

# Stop if no records remain
if (nrow(occ_std) == 0L) {
  stop("No occurrence records remain after cleaning. Check input data.")
}


# ============================================================
# 1.0.9  ADD UNIQUE POINT ID
# ============================================================

occ_std$point_id <- seq_len(nrow(occ_std))   # Sequential integer ID


# ============================================================
# 1.0.10  SPATIAL THINNING WITHIN YEAR-MONTH GROUPS
#
# Records from different year-month combinations are always
# retained regardless of proximity — they have different
# environmental conditions and are ecologically independent.
# Thinning is applied only WITHIN each year-month group to
# remove duplicate sampling of the same event at the same
# location in the same month of the same year.
#
# Minimum distance: 1 km within each group.
# ============================================================

cat("===================================================\n")
cat("SPATIAL THINNING (1 km, within year-month groups)\n")
cat("===================================================\n\n")

cat(sprintf("Records before thinning: %d\n", nrow(occ_std)))

THIN_DIST_KM <- 1   # Minimum distance in km within each group

# Get all unique year-month combinations present in the data
ym_groups <- unique(paste(occ_std$year, occ_std$month_num, sep = "_"))
cat(sprintf("Unique year-month groups: %d\n\n", length(ym_groups)))

kept_rows_list <- list()   # Accumulate kept row indices per group

for (grp in ym_groups) {
  
  parts  <- strsplit(grp, "_")[[1L]]
  yr_grp <- as.integer(parts[1L])
  mn_grp <- as.integer(parts[2L])
  
  # Subset rows belonging to this year-month group
  grp_idx <- which(occ_std$year == yr_grp &
                     occ_std$month_num == mn_grp)
  grp_df  <- occ_std[grp_idx, ]
  
  if (nrow(grp_df) == 1L) {
    # Only one record in this group — keep it without thinning
    kept_rows_list[[grp]] <- grp_idx
    next
  }
  
  # Run spThin on this group only
  grp_df$species <- "RVF"
  
  thin_result <- tryCatch(
    spThin::thin(
      loc.data                 = grp_df,
      lat.col                  = "lat",
      long.col                 = "lon",
      spec.col                 = "species",
      thin.par                 = THIN_DIST_KM,
      reps                     = 10,    # Fewer reps per group for speed
      locs.thinned.list.return = TRUE,
      write.files              = FALSE,
      write.log.file           = FALSE,
      verbose                  = FALSE
    ),
    error = function(e) {
      warning(sprintf("spThin failed for group %s: %s — keeping all",
                      grp, e$message))
      NULL
    }
  )
  
  if (is.null(thin_result)) {
    # spThin failed for this group — keep all records
    kept_rows_list[[grp]] <- grp_idx
    next
  }
  
  thinned_coords <- thin_result[[1L]]
  
  lon_col <- if ("Longitude" %in% names(thinned_coords)) "Longitude" else
    names(thinned_coords)[1L]
  lat_col <- if ("Latitude"  %in% names(thinned_coords)) "Latitude"  else
    names(thinned_coords)[2L]
  
  # Match back using rounded coordinate keys
  thin_keys <- paste(round(thinned_coords[[lon_col]], 5L),
                     round(thinned_coords[[lat_col]], 5L), sep = "_")
  grp_keys  <- paste(round(grp_df$lon, 5L),
                     round(grp_df$lat, 5L), sep = "_")
  
  keep_in_grp <- grp_idx[grp_keys %in% thin_keys]
  kept_rows_list[[grp]] <- keep_in_grp
}

# Combine all kept indices and subset occ_std
all_kept  <- sort(unlist(kept_rows_list))
presence_data <- occ_std[all_kept, ]
presence_data$species  <- NULL
presence_data$point_id <- seq_len(nrow(presence_data))

n_removed_thin <- nrow(occ_std) - nrow(presence_data)

cat(sprintf("After thinning (within groups) : %d records\n", nrow(presence_data)))
cat(sprintf("Removed by thinning            : %d records\n", n_removed_thin))
cat(sprintf("Retention rate                 : %.1f%%\n\n",
            100 * nrow(presence_data) / nrow(occ_std)))

if (nrow(presence_data) == 0L)
  stop("No records remain after spatial thinning.")


# ============================================================
# 1.0.11  PRINT MONTHLY AND ANNUAL DISTRIBUTION
# ============================================================

cat("Month distribution after thinning:\n")
month_tab <- table(factor(presence_data$month_num,
                          levels = 1:12,
                          labels = month.abb))   # Jan through Dec
print(month_tab)
plot(month_tab)
cat("\n")

cat("Year distribution after thinning:\n")
print(table(presence_data$year))
plot(table(presence_data$year))
cat("\n")


# ============================================================
# 1.0.12  SAVE THINNING REPORT CSV
# ============================================================

thinning_report <- data.frame(
  metric = c(
    "raw_records_loaded",
    "removed_missing_coord_or_year",
    "removed_coord_out_of_range",
    "removed_year_out_of_range",
    "removed_unrecognised_month",
    "removed_duplicates",
    "before_thinning",
    "removed_by_thinning",
    "final_presence_count",
    "retention_pct"
  ),
  value = c(
    n_before,                              # Raw count from Excel
    n_removed_missing,                     # Missing coord / year
    n_coord_flagged,                       # Out-of-range coordinates
    n_year_flagged,                        # Out-of-range year
    n_removed_month,                       # Unparseable month
    n_removed_dedup,                       # Duplicates removed
    nrow(occ_std) - 1L,                   # Count before thinning (occ_std still has species col)
    n_removed_thin,                        # Thinning removed
    nrow(presence_data),                   # Final count
    round(100 * nrow(presence_data) /
            max(nrow(occ_std) - 1L, 1L), 2) # Retention percentage
  ),
  stringsAsFactors = FALSE
)

thinning_csv <- file.path(dir_diagnostics, "thinning_report.csv")
write.csv(thinning_report, thinning_csv, row.names = FALSE)
cat(sprintf("Thinning report saved:\n  %s\n\n", thinning_csv))


# ============================================================
# 1.0.13  CLEAN TEMPORARY OBJECTS FROM ENVIRONMENT
# ============================================================

# Remove intermediate objects that are no longer needed
rm(raw_occ, occ_std, thinned_result, thinned_coords,
   dedup_key, month_tab, missing_coord, missing_year,
   coord_out_of_range, year_out_of_range, month_invalid)

.log("Section 1.0 complete — occurrence data loaded and thinned")


# ============================================================
# 1.0.14  SUMMARY
# ============================================================

cat("===================================================\n")
cat("SECTION 1.0 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("Final presence_data  : %d records\n", nrow(presence_data)))
cat(sprintf("Columns              : %s\n",
            paste(names(presence_data), collapse = ", ")))
cat(sprintf("Year range           : %d – %d\n",
            min(presence_data$year), max(presence_data$year)))
cat(sprintf("Months represented   : %s\n",
            paste(sort(unique(presence_data$month_num)), collapse = ", ")))
cat("\nProceed to section_1_1_climate_processing.R\n\n")



############################################
# SECTION 1.1 — CLIMATE PROCESSING
#
# REQUIRES:
#   section_0_variables.R
#   section_0_1_directory_setup.R
#   section_0_2_dependencies.R
#
# PRODUCES:
#   yearmonth_weather_cache[[yr]][[m]]
#   monthly_weather_cache[[m]]
#   clim_means[[var]][[m]]
#   .compute_anomaly()
#   .get_lag_raster()
############################################

cat("===================================================\n")
cat("SECTION 1.1 — CLIMATE PROCESSING\n")
cat("===================================================\n\n")

required_objects <- c("weather_dir", "ANOMALY_VARS", "LAG_VARS",
                      "GLOBAL_SEED", ".log", ".parse_year", ".safe_resample")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L) {
  stop(paste0("Missing: ", paste(missing_obj, collapse = ", "),
              "\nRun sections 0, 0.1, 0.2 first."))
}

if (!dir.exists(weather_dir)) {
  stop(sprintf("weather_dir not found: %s", weather_dir))
}


# ============================================================
# PART A — LIST AND PARSE WEATHER FILES
# ============================================================

weather_files <- list.files(
  weather_dir,
  pattern     = "\\.tif$|\\.tiff$",
  full.names  = TRUE,
  ignore.case = TRUE
)

if (length(weather_files) == 0L) {
  stop(sprintf("No .tif files found in weather_dir:\n  %s", weather_dir))
}

cat(sprintf("Weather files found: %d\n\n", length(weather_files)))

all_file_years <- .parse_year(weather_files)

all_years <- sort(unique(all_file_years[
  !is.na(all_file_years) &
    all_file_years >= 2000L &
    all_file_years <= 2030L
]))

if (length(all_years) == 0L) {
  stop(paste0(
    "Could not parse any years from weather filenames.\n",
    "Expected pattern: anything_YYYY_MM_anything.tif\n",
    "Sample files: ",
    paste(head(basename(weather_files), 3), collapse = ", ")
  ))
}

cat(sprintf("Years detected in weather_dir: %s\n\n",
            paste(all_years, collapse = ", ")))


# ============================================================
# PART B — SAFE YEAR-MONTH CACHE ACCESSOR
# ============================================================

.get_ym_raster <- function(cache, yr_chr, m_num) {
  yr_slot <- cache[[yr_chr]]
  if (is.null(yr_slot)) return(NULL)
  m_num <- as.integer(m_num)
  if (is.na(m_num) || m_num < 1L || m_num > 12L) return(NULL)
  yr_slot[[m_num]]
}


# ============================================================
# PART C — INITIALISE CACHES
# ============================================================

monthly_weather_cache   <- vector("list", 12L)
yearmonth_weather_cache <- list()
for (yr in all_years) {
  yearmonth_weather_cache[[as.character(yr)]] <- vector("list", 12L)
}


# ============================================================
# PART D — MAIN LOADING LOOP (one calendar month at a time)
# ============================================================

cat("Building year-month and climatological caches...\n\n")

for (m_num in 1:12) {
  
  month_fmt  <- sprintf("%02d", m_num)
  month_name <- month.name[m_num]
  
  pattern     <- paste0("_[0-9]{4}_", month_fmt, "_")
  month_files <- weather_files[
    grepl(pattern, basename(weather_files), ignore.case = TRUE, perl = FALSE)
  ]
  
  if (length(month_files) == 0L) {
    cat(sprintf("  %s : no files found — skipped\n", month_name))
    next
  }
  
  cat(sprintf("  %s : %d file(s)\n", month_name, length(month_files)))
  
  file_years     <- .parse_year(month_files)
  loaded_rasters <- list()
  
  for (fi in seq_along(month_files)) {
    
    yr <- file_years[fi]
    if (is.na(yr)) next
    yr_chr <- as.character(yr)
    
    tryCatch({
      
      r     <- terra::rast(month_files[fi])
      avail <- names(r)[nchar(names(r)) > 0L]
      
      if (length(avail) == 0L) next
      
      yearmonth_weather_cache[[yr_chr]][[m_num]] <- r
      loaded_rasters[[yr_chr]]                   <- r
      
    }, error = function(e) {
      cat(sprintf("    %d: load error — %s\n", yr, e$message))
    })
  }
  
  if (length(loaded_rasters) == 0L) {
    cat(sprintf("    No rasters loaded for %s\n", month_name))
    next
  }
  
  tryCatch({
    
    all_var_names <- unique(unlist(lapply(loaded_rasters, names)))
    
    averaged_layers <- lapply(all_var_names, function(vname) {
      
      var_layers <- lapply(loaded_rasters, function(r) {
        if (vname %in% names(r)) r[[vname]] else NULL
      })
      var_layers <- var_layers[!sapply(var_layers, is.null)]
      if (length(var_layers) == 0L) return(NULL)
      
      ref <- var_layers[[1L]]
      
      if (length(var_layers) > 1L) {
        var_layers <- lapply(var_layers, function(r) {
          grids_match <-
            isTRUE(all.equal(terra::ext(r), terra::ext(ref), tolerance = 1e-6)) &&
            isTRUE(all.equal(terra::res(r), terra::res(ref), tolerance = 1e-8)) &&
            terra::nrow(r) == terra::nrow(ref) &&
            terra::ncol(r) == terra::ncol(ref)
          if (grids_match) r else terra::resample(r, ref, method = "bilinear")
        })
        avg_r <- mean(terra::rast(var_layers), na.rm = TRUE)
      } else {
        avg_r <- var_layers[[1L]]
      }
      
      names(avg_r) <- vname
      avg_r
    })
    
    averaged_layers <- averaged_layers[!sapply(averaged_layers, is.null)]
    if (length(averaged_layers) == 0L) stop("No averaged layers produced")
    
    monthly_weather_cache[[m_num]] <- terra::rast(averaged_layers)
    
    cat(sprintf("    Clim mean: %d year(s) | vars: %s\n",
                length(loaded_rasters),
                paste(names(monthly_weather_cache[[m_num]]), collapse = ", ")))
    
  }, error = function(e) {
    cat(sprintf("    Clim mean FAILED for %s: %s\n", month_name, e$message))
    monthly_weather_cache[[m_num]] <<- NULL
  })
}

cat("\n")


# ============================================================
# PART E — VALIDATE CACHES
# ============================================================

valid_months <- which(!sapply(monthly_weather_cache, is.null))

if (length(valid_months) == 0L) {
  stop(paste0(
    "monthly_weather_cache is entirely empty.\n",
    "Check weather_dir path and file naming convention."
  ))
}

cat(sprintf("Climatological cache: %d of 12 months ready (%s)\n\n",
            length(valid_months),
            paste(month.name[valid_months], collapse = ", ")))

ym_counts <- sapply(names(yearmonth_weather_cache), function(yr) {
  sum(!sapply(yearmonth_weather_cache[[yr]], is.null))
})

cat("Year-month cache summary:\n")
for (yr in sort(names(ym_counts))) {
  cat(sprintf("  %s : %d / 12 months\n", yr, ym_counts[yr]))
}

valid_years <- sort(names(ym_counts)[ym_counts > 0L])
cat(sprintf("\nYear-month cache: %d years, %d total entries\n\n",
            length(valid_years), sum(ym_counts)))

if (length(valid_years) == 0L) {
  stop("yearmonth_weather_cache is empty. Check file naming and variable names.")
}


# ============================================================
# PART F — BUILD clim_means
# ============================================================

cat("Building clim_means...\n")

ANOMALY_VARS_AVAIL <- intersect(
  ANOMALY_VARS,
  unique(unlist(lapply(
    monthly_weather_cache[valid_months],
    function(r) if (!is.null(r)) names(r) else NULL
  )))
)

missing_anom <- setdiff(ANOMALY_VARS, ANOMALY_VARS_AVAIL)
if (length(missing_anom) > 0L) {
  warning(sprintf(
    "ANOMALY_VARS not found in weather rasters: %s",
    paste(missing_anom, collapse = ", ")
  ))
}

clim_means <- list()
for (vname in ANOMALY_VARS_AVAIL) {
  clim_means[[vname]] <- vector("list", 12L)
}

for (m_num in valid_months) {
  clim_r <- monthly_weather_cache[[m_num]]
  if (is.null(clim_r)) next
  for (vname in ANOMALY_VARS_AVAIL) {
    if (!vname %in% names(clim_r)) next
    clim_means[[vname]][[m_num]] <- clim_r[[vname]]
  }
}

cat("clim_means coverage:\n")
for (vname in ANOMALY_VARS_AVAIL) {
  n_avail <- sum(!sapply(clim_means[[vname]], is.null))
  cat(sprintf("  %-12s : %d / 12 months\n", vname, n_avail))
}
cat("\n")


# ============================================================
# PART G — ANOMALY HELPER FUNCTION
# ============================================================

.compute_anomaly <- function(raw_raster, var_name, month_num) {
  
  month_num <- as.integer(month_num)
  
  if (!var_name %in% names(clim_means)) {
    warning(sprintf(".compute_anomaly: '%s' not in clim_means", var_name))
    return(NULL)
  }
  
  clim_r <- clim_means[[var_name]][[month_num]]
  
  if (is.null(clim_r)) {
    warning(sprintf(".compute_anomaly: no climatological mean for %s month %d",
                    var_name, month_num))
    return(NULL)
  }
  
  if (!var_name %in% names(raw_raster)) {
    warning(sprintf(".compute_anomaly: '%s' not in raw_raster layers", var_name))
    return(NULL)
  }
  
  raw_layer <- raw_raster[[var_name]]
  
  clim_aligned <- tryCatch(
    .safe_resample(clim_r, raw_layer, method = "bilinear",
                   label = paste0("clim_", var_name)),
    error = function(e) NULL
  )
  
  if (is.null(clim_aligned)) return(NULL)
  
  anom <- tryCatch(
    raw_layer - clim_aligned,
    error = function(e) {
      warning(sprintf(".compute_anomaly subtraction failed for %s: %s",
                      var_name, e$message))
      NULL
    }
  )
  
  if (!is.null(anom)) {
    names(anom) <- paste0(tolower(var_name), "_anomaly")
  }
  
  anom
}






# ============================================================
# PART H — LAG HELPER FUNCTION
# ============================================================
.get_lag_raster <- function(yr_chr, month_num, lag_steps, var_name) {
  
  month_num <- as.integer(month_num)
  lag_steps <- as.integer(lag_steps)
  yr_int    <- suppressWarnings(as.integer(yr_chr))
  
  lag_month <- month_num - lag_steps
  lag_year  <- yr_int
  
  while (lag_month < 1L) {
    lag_month <- lag_month + 12L
    lag_year  <- lag_year - 1L
  }
  
  lag_yr_chr <- as.character(lag_year)
  
  # Map short lag name to full clim_means/cache key
  clim_key <- switch(tolower(var_name),
                     "precip" = "precip_mm",
                     "mndwi"  = "MNDWI",
                     var_name)   # fallback — use as-is
  
  # Attempt 1: year-specific raster
  lag_r <- .get_ym_raster(yearmonth_weather_cache, lag_yr_chr, lag_month)
  
  if (!is.null(lag_r) && clim_key %in% names(lag_r)) {
    out        <- lag_r[[clim_key]]
    names(out) <- paste0(tolower(var_name), "_lag", lag_steps)
    return(out)
  }
  
  # Attempt 2: climatological mean
  clim_lag <- clim_means[[clim_key]][[lag_month]]
  
  if (!is.null(clim_lag)) {
    out        <- clim_lag
    names(out) <- paste0(tolower(var_name), "_lag", lag_steps)
    return(out)
  }
  
  warning(sprintf(
    ".get_lag_raster: no data for %s lag%d (target %s-%02d)",
    var_name, lag_steps, lag_yr_chr, lag_month
  ))
  return(NULL)
}


# Quick functional test
cat("precip_lag3:", !is.null(.get_lag_raster("clim", 4L, 3L, "precip")), "\n")
cat("mndwi_lag3: ", !is.null(.get_lag_raster("clim", 4L, 3L, "MNDWI")),  "\n")






# ============================================================
# PART I — VERIFY HELPERS WITH SPOT CHECK
# ============================================================

cat("Verifying helper functions with spot check...\n")

test_month <- valid_months[1L]
test_yr    <- valid_years[1L]
test_wx    <- .get_ym_raster(yearmonth_weather_cache, test_yr, test_month)

if (!is.null(test_wx)) {
  
  cat(sprintf("  Test raster: %s month %d | layers: %s\n",
              test_yr, test_month, paste(names(test_wx), collapse = ", ")))
  
  for (av in ANOMALY_VARS_AVAIL) {
    anom_test <- .compute_anomaly(test_wx, av, test_month)
    cat(sprintf("  .compute_anomaly('%s', %d): %s\n",
                av, test_month,
                if (!is.null(anom_test)) paste("OK —", names(anom_test))
                else "NULL (check clim_means coverage)"))
  }
  
  for (lv in LAG_VARS) {
    for (ls in 1:3) {
      lag_test <- .get_lag_raster(test_yr, test_month, ls, lv)
      cat(sprintf("  .get_lag_raster('%s', %d, lag%d, '%s'): %s\n",
                  test_yr, test_month, ls, lv,
                  if (!is.null(lag_test)) paste("OK —", names(lag_test))
                  else "NULL (check cache coverage)"))
    }
  }
  
} else {
  cat("  WARNING: spot-check raster is NULL — review cache loading above.\n")
}

cat("\n")

.log("Section 1.1 complete — climate caches and helpers ready")


# ============================================================
# SUMMARY
# ============================================================

cat("===================================================\n")
cat("SECTION 1.1 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("monthly_weather_cache   : %d months ready\n", length(valid_months)))
cat(sprintf("yearmonth_weather_cache : %d years, %d entries\n",
            length(valid_years), sum(ym_counts)))
cat(sprintf("clim_means              : %d variable(s)\n", length(clim_means)))
cat(sprintf("ANOMALY_VARS available  : %s\n",
            paste(ANOMALY_VARS_AVAIL, collapse = ", ")))
cat(sprintf("LAG_VARS                : %s\n", paste(LAG_VARS, collapse = ", ")))
cat("Helpers ready: .get_ym_raster(), .compute_anomaly(), .get_lag_raster()\n")
cat("\nProceed to section_1_2_static_processing.R\n\n")



############################################
# SECTION 1.2 — STATIC VARIABLE PROCESSING
#
# REQUIRES:
#   section_0_variables.R
#   section_0_1_directory_setup.R
#   section_0_2_dependencies.R
#
# PRODUCES:
#   topography       — SpatRaster: elevation_m, slope_deg, aspect_deg
#   ruminant_density — SpatRaster: single layer (head/km²)
############################################

cat("===================================================\n")
cat("SECTION 1.2 — STATIC VARIABLE PROCESSING\n")
cat("===================================================\n\n")


# ── Guard ─────────────────────────────────────────────────────────────────────
required_objects <- c("topography_dir", "livestock_dir",
                      "dir_diagnostics", ".log", ".safe_resample")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L) {
  stop(paste0("Missing: ", paste(missing_obj, collapse = ", "),
              "\nRun sections 0, 0.1, 0.2 first."))
}

for (d in c(topography_dir, livestock_dir)) {
  if (!dir.exists(d)) {
    stop(sprintf("Directory not found:\n  %s\nCheck path in section_0_variables.R", d))
  }
}


# ============================================================
# 1.2.1  LOAD TOPOGRAPHY RASTER
# ============================================================

cat("---------------------------------------------------\n")
cat("1.2.1  TOPOGRAPHY\n")
cat("---------------------------------------------------\n\n")

topo_files <- list.files(
  topography_dir,
  pattern     = "\\.tif$|\\.tiff$",
  full.names  = TRUE,
  ignore.case = TRUE
)

if (length(topo_files) == 0L) {
  stop(sprintf("No .tif files found in topography_dir:\n  %s", topography_dir))
}

cat(sprintf("Topography file(s) found: %d\n", length(topo_files)))

topo_raw <- tryCatch(
  terra::rast(topo_files[1L]),
  error = function(e) stop(sprintf("Cannot load topography raster: %s", e$message))
)

cat(sprintf("Loaded: %d layer(s) | res: %.4f deg | CRS: %s\n",
            terra::nlyr(topo_raw),
            terra::res(topo_raw)[1L],
            terra::crs(topo_raw, describe = TRUE)$name))
cat(sprintf("Layer names: %s\n\n", paste(names(topo_raw), collapse = ", ")))


# ============================================================
# 1.2.2  RENAME / DERIVE SLOPE AND ASPECT
# ============================================================

layer_names_lower <- tolower(names(topo_raw))

has_elevation <- any(grepl("elev|dem|altitude|srtm", layer_names_lower))
has_slope     <- any(grepl("slope", layer_names_lower))
has_aspect    <- any(grepl("aspect", layer_names_lower))

if (has_elevation && has_slope && has_aspect) {
  
  cat("Raster contains elevation, slope, and aspect layers — renaming.\n")
  
  elev_idx   <- which(grepl("elev|dem|altitude|srtm", layer_names_lower))[1L]
  slope_idx  <- which(grepl("slope",                   layer_names_lower))[1L]
  aspect_idx <- which(grepl("aspect",                  layer_names_lower))[1L]
  
  names(topo_raw)[elev_idx]   <- "elevation_m"
  names(topo_raw)[slope_idx]  <- "slope_deg"
  names(topo_raw)[aspect_idx] <- "aspect_deg"
  
  topography <- topo_raw[[c("elevation_m", "slope_deg", "aspect_deg")]]
  
} else if (has_elevation && terra::nlyr(topo_raw) == 1L) {
  
  cat("Single elevation layer detected — computing slope and aspect.\n")
  
  elev_idx <- which(grepl("elev|dem|altitude|srtm", layer_names_lower))[1L]
  names(topo_raw)[elev_idx] <- "elevation_m"
  elev_layer <- topo_raw[["elevation_m"]]
  
  cat("  Computing slope (degrees)...\n")
  slope_layer  <- terra::terrain(elev_layer, v = "slope",  unit = "degrees")
  names(slope_layer)  <- "slope_deg"
  
  cat("  Computing aspect (degrees)...\n")
  aspect_layer <- terra::terrain(elev_layer, v = "aspect", unit = "degrees")
  names(aspect_layer) <- "aspect_deg"
  
  topography <- c(elev_layer, slope_layer, aspect_layer)
  
} else if (terra::nlyr(topo_raw) >= 3L) {
  
  cat("Multi-layer topography raster — assigning names positionally.\n")
  names(topo_raw)[1L] <- "elevation_m"
  names(topo_raw)[2L] <- "slope_deg"
  names(topo_raw)[3L] <- "aspect_deg"
  topography <- topo_raw[[1L:3L]]
  
} else if (terra::nlyr(topo_raw) == 1L) {
  
  cat("Single unrecognised layer — treating as elevation, computing slope and aspect.\n")
  names(topo_raw)[1L] <- "elevation_m"
  elev_layer <- topo_raw[["elevation_m"]]
  
  slope_layer  <- terra::terrain(elev_layer, v = "slope",  unit = "degrees")
  names(slope_layer)  <- "slope_deg"
  aspect_layer <- terra::terrain(elev_layer, v = "aspect", unit = "degrees")
  names(aspect_layer) <- "aspect_deg"
  
  topography <- c(elev_layer, slope_layer, aspect_layer)
  
} else {
  stop(paste0(
    "Cannot determine topography layer structure.\n",
    "Expected one of: single elevation DEM, or raster with slope and aspect layers.\n",
    "Layer names found: ", paste(names(topo_raw), collapse = ", ")
  ))
}

cat(sprintf("\ntopography SpatRaster: %d layers — %s\n",
            terra::nlyr(topography),
            paste(names(topography), collapse = ", ")))

for (lyr in names(topography)) {
  vals <- terra::values(topography[[lyr]], mat = FALSE, na.rm = TRUE)
  cat(sprintf("  %-12s : min=%.2f  mean=%.2f  max=%.2f\n",
              lyr,
              min(vals,    na.rm = TRUE),
              mean(vals,   na.rm = TRUE),
              max(vals,    na.rm = TRUE)))
}
cat("\n")


# ============================================================
# 1.2.3  LOAD AND PROCESS LIVESTOCK RASTERS
# ============================================================

cat("---------------------------------------------------\n")
cat("1.2.3  LIVESTOCK DENSITY\n")
cat("---------------------------------------------------\n\n")

livestock_files <- list(
  cattle = file.path(livestock_dir, "GLW4-2020.D-DA.CTL.tif"),
  goats  = file.path(livestock_dir, "GLW4-2020.D-DA.GTS.tif"),
  sheep  = file.path(livestock_dir, "GLW4-2020.D-DA.SHP.tif")
)

livestock_band_names <- c(
  cattle = "cattle_per_km2",
  goats  = "goats_per_km2",
  sheep  = "sheep_per_km2"
)

missing_ls_files <- names(livestock_files)[
  !sapply(livestock_files, file.exists)
]


if (length(missing_ls_files) > 0L) {
  stop(paste0(
    "Livestock raster file(s) not found:\n",
    paste0("  ", unlist(livestock_files[missing_ls_files]), collapse = "\n"),
    "\nCheck livestock_dir in section_0_variables.R:\n  ", livestock_dir
  ))
}

cat("All 3 livestock raster files found.\n\n")


# ── Helper: load one GLW4 raster and convert to density ──────────────────────
.load_livestock <- function(filepath, band_name, ref_raster) {
  
  cat(sprintf("  Loading %s...\n", basename(filepath)))
  
  raw_r <- tryCatch(
    terra::rast(filepath),
    error = function(e) stop(sprintf("Cannot read %s: %s",
                                     filepath, e$message))
  )
  
  cat(sprintf("    Resolution: %.4f deg | CRS: %s\n",
              terra::res(raw_r)[1L],
              terra::crs(raw_r, describe = TRUE)$name))
  
  cell_area_km2 <- tryCatch(
    terra::cellSize(raw_r, unit = "km"),
    error = function(e) {
      warning(sprintf("cellSize() failed for %s — using approximation", band_name))
      res_deg     <- terra::res(raw_r)[1L]
      approx_area <- (res_deg * 111.32) * (res_deg * 111.32 * cos(1.5 * pi / 180))
      approx_r    <- raw_r
      terra::values(approx_r) <- approx_area
      approx_r
    }
  )
  
  density_r          <- raw_r / cell_area_km2
  names(density_r)   <- band_name
  density_r[density_r < 0] <- NA
  
  uganda_ext_buf <- terra::ext(ref_raster) * 1.02
  tryCatch(
    density_r <- terra::crop(density_r, uganda_ext_buf),
    error = function(e) warning(sprintf(
      "Crop failed for %s: %s", band_name, e$message))
  )
  
  if (!terra::same.crs(density_r, ref_raster)) {
    cat(sprintf("    Reprojecting %s to match topography CRS...\n", band_name))
    density_r <- terra::project(density_r, terra::crs(ref_raster),
                                method = "bilinear")
  }
  
  resampled_r <- tryCatch(
    terra::resample(density_r, ref_raster, method = "bilinear"),
    error = function(e) stop(sprintf("Resample failed for %s: %s",
                                     band_name, e$message))
  )
  names(resampled_r) <- band_name
  
  vals <- na.omit(terra::values(resampled_r, mat = FALSE))
  cat(sprintf("    Resampled | min=%.2f  median=%.2f  mean=%.2f  max=%.2f\n",
              min(vals), median(vals), mean(vals), max(vals)))
  
  resampled_r
}


# ── Load all three species ────────────────────────────────────────────────────
ref_grid <- topography[["elevation_m"]]   # Use elevation layer as reference grid

livestock_layers <- list()

for (sp in names(livestock_files)) {
  livestock_layers[[sp]] <- tryCatch(
    .load_livestock(livestock_files[[sp]],
                    livestock_band_names[[sp]],
                    ref_grid),
    error = function(e) stop(sprintf(
      "Failed to load livestock raster for %s:\n  %s", sp, e$message))
  )
}


# ============================================================
# 1.2.4  POOL INTO RUMINANT DENSITY
# ============================================================

cat("\nPooling cattle + goats + sheep into ruminant_density...\n")

ruminant_density <- livestock_layers[["cattle"]] +
  livestock_layers[["goats"]]  +
  livestock_layers[["sheep"]]

names(ruminant_density) <- "ruminant_density"

rd_vals <- na.omit(terra::values(ruminant_density, mat = FALSE))
cat(sprintf("ruminant_density | min=%.2f  median=%.2f  mean=%.2f  max=%.2f\n\n",
            min(rd_vals), median(rd_vals), mean(rd_vals), max(rd_vals)))


# ============================================================
# 1.2.5  SANITY CHECKS
# ============================================================

cat("Sanity checks:\n")

topo_valid <- !is.na(terra::values(topography[["elevation_m"]], mat = FALSE))

n_topo_valid <- sum(topo_valid)

for (lyr in names(topography)) {
  lyr_valid <- !is.na(terra::values(topography[[lyr]], mat = FALSE))
  pct <- sum(lyr_valid) / n_topo_valid * 100
  cat(sprintf("  topography  %-12s : %.1f%% valid pixels\n", lyr, pct))
}

rd_valid <- !is.na(terra::values(ruminant_density, mat = FALSE))
pct_rd   <- sum(rd_valid & topo_valid) / n_topo_valid * 100
cat(sprintf("  ruminant_density     : %.1f%% of Uganda pixels valid\n", pct_rd))

if (pct_rd < 50) {
  warning("ruminant_density covers fewer than 50% of Uganda pixels — check raster extent and CRS.")
}

grids_match <- isTRUE(all.equal(terra::ext(ruminant_density),
                                terra::ext(topography[["elevation_m"]]),
                                tolerance = 1e-4))
cat(sprintf("  Grid alignment (topo vs ruminant): %s\n\n",
            if (grids_match) "MATCH" else "MISMATCH — check resampling"))


# ============================================================
# 1.2.6  SAVE SUMMARY TO DIAGNOSTICS
# ============================================================

static_summary <- data.frame(
  layer = c(names(topography), "ruminant_density"),
  min   = sapply(c(names(topography), "ruminant_density"), function(l) {
    r <- if (l == "ruminant_density") ruminant_density else topography[[l]]
    round(min(terra::values(r, na.rm = TRUE), na.rm = TRUE), 4)
  }),
  mean  = sapply(c(names(topography), "ruminant_density"), function(l) {
    r <- if (l == "ruminant_density") ruminant_density else topography[[l]]
    round(mean(terra::values(r, na.rm = TRUE), na.rm = TRUE), 4)
  }),
  max   = sapply(c(names(topography), "ruminant_density"), function(l) {
    r <- if (l == "ruminant_density") ruminant_density else topography[[l]]
    round(max(terra::values(r, na.rm = TRUE), na.rm = TRUE), 4)
  }),
  stringsAsFactors = FALSE
)

static_csv <- file.path(dir_diagnostics, "static_variables_summary.csv")
write.csv(static_summary, static_csv, row.names = FALSE)
cat(sprintf("Static variable summary saved:\n  %s\n\n", static_csv))

rm(topo_raw, topo_files, livestock_layers, livestock_files,
   cell_area_km2, density_r, rd_vals, rd_valid, topo_valid,
   layer_names_lower, has_elevation, has_slope, has_aspect)

.log("Section 1.2 complete — topography and ruminant_density ready")


# ============================================================
# SUMMARY
# ============================================================

cat("===================================================\n")
cat("SECTION 1.2 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("topography       : %d layers — %s\n",
            terra::nlyr(topography),
            paste(names(topography), collapse = ", ")))
cat(sprintf("ruminant_density : 1 layer  — ruminant_density\n"))
cat(sprintf("Reference grid   : %d rows x %d cols | res %.4f deg\n",
            terra::nrow(topography),
            terra::ncol(topography),
            terra::res(topography)[1L]))
cat("\nNOTE: elevation_m is retained for reference only.\n")
cat("      slope_deg and aspect_deg are the modelling predictors.\n")
cat("\nProceed to section_1_3_land_cover_processing.R\n\n")





############################################
# SECTION 1.3 — LAND COVER PROCESSING
#
# APPROACH:
#   Reads raw 500m MODIS IGBP integer rasters
#   (Uganda_LC_Type1_YYYY.tif), converts each
#   RVF-relevant class to a binary 0/1 layer,
#   then aggregates 2x2 blocks with mean() to
#   produce true proportions at ~1km resolution.
#   Finally snaps to topography reference grid.
#
#   This approach correctly preserves spatial
#   alignment — terra::aggregate() uses the
#   raster's geographic coordinates internally,
#   avoiding the stripe artefact that occurs
#   with manual matrix/array indexing.
#
# EXPECTED INPUT FILES:
#   Uganda_LC_Type1_YYYY.tif — one per year,
#   single band, integer IGBP class codes
#
# REQUIRES:
#   section_0_variables.R (IGBP_CLASS_MAP,
#     RVF_CLASS_NAMES, lc_dir)
#   section_1_2_static_processing.R (topography)
#
# PRODUCES:
#   annual_lc_cache[[year_chr]] — multi-layer
#     SpatRaster of LC proportions per year,
#     snapped to topography 1km grid
############################################

cat("===================================================\n")
cat("SECTION 1.3 — LAND COVER PROCESSING\n")
cat("===================================================\n\n")


# ── Guard ─────────────────────────────────────────────────────────────────────
required_objects <- c("lc_dir", "IGBP_CLASS_MAP", "RVF_CLASS_NAMES",
                      "topography", "dir_diagnostics", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste0("Missing: ", paste(missing_obj, collapse = ", "),
              "\nRun sections 0, 0.1, 0.2, 1.2 first."))

if (!dir.exists(lc_dir))
  stop(sprintf("lc_dir not found:\n  %s", lc_dir))

if (!inherits(topography, "SpatRaster"))
  stop("topography is not a SpatRaster. Run section 1.2 first.")


# ── IGBP class integers from IGBP_CLASS_MAP ───────────────────────────────────
# IGBP_CLASS_MAP defined in section 0:
#   names  = integer codes as strings ("2","6","7",...)
#   values = lc_ column names
RVF_CLASSES <- as.integer(names(IGBP_CLASS_MAP))

cat(sprintf("RVF-relevant classes: %d\n", length(RVF_CLASSES)))
for (i in seq_along(RVF_CLASSES))
  cat(sprintf("  class %2d -> %s\n", RVF_CLASSES[i], RVF_CLASS_NAMES[i]))
cat("\n")


# ── List raw MODIS LC files ───────────────────────────────────────────────────
# Expected filename pattern: Uganda_LC_Type1_YYYY.tif
lc_raw_files <- list.files(
  lc_dir,
  pattern    = "^Uganda_LC_Type1_\\d{4}\\.tif$",
  full.names = TRUE
)

if (length(lc_raw_files) == 0L) {
  stop(paste0(
    "No raw LC files found in lc_dir:\n  ", lc_dir,
    "\nExpected filenames: Uganda_LC_Type1_YYYY.tif\n",
    "All files present:\n  ",
    paste(head(basename(list.files(lc_dir)), 10L), collapse="\n  ")
  ))
}

lc_raw_years <- as.integer(
  sub(".*Uganda_LC_Type1_(\\d{4})\\.tif$", "\\1",
      basename(lc_raw_files)))

ord          <- order(lc_raw_years)
lc_raw_files <- lc_raw_files[ord]
lc_raw_years <- lc_raw_years[ord]

cat(sprintf("Raw LC files found: %d (years %d to %d)\n\n",
            length(lc_raw_files),
            min(lc_raw_years),
            max(lc_raw_years)))


# ── Helper: upscale 500m IGBP to 1km proportions ─────────────────────────────
#
# For each RVF-relevant class:
#   1. Create binary raster: 1 where pixel == class, 0 elsewhere, NA = no data
#   2. Aggregate 2x2 blocks with mean() — produces proportion of class in block
#      na.rm=TRUE so boundary NA pixels do not inflate denominators
#   3. Stack all class proportion layers
#   4. Snap to topography grid
#
# terra::aggregate() uses the raster's own geographic coordinates to define
# 2x2 blocks — this is critical for correct spatial alignment and avoids
# the vertical stripe artefact caused by manual row/column indexing.

.upscale_lc_to_proportions <- function(lc_500m_path, year,
                                       out_dir, rvf_classes,
                                       rvf_names) {
  
  cat(sprintf("  Upscaling year %d...\n", year))
  
  r500 <- tryCatch(
    terra::rast(lc_500m_path),
    error = function(e) stop(sprintf(
      "Cannot read %s: %s", lc_500m_path, e$message))
  )
  
  if (terra::nlyr(r500) != 1L)
    stop(sprintf("Expected 1 band, found %d in %s",
                 terra::nlyr(r500), lc_500m_path))
  
  names(r500) <- "LC_Type1"
  
  cat(sprintf("    Input: %d x %d pixels | res %.4f deg | CRS: %s\n",
              terra::nrow(r500), terra::ncol(r500),
              terra::res(r500)[1L],
              terra::crs(r500, describe=TRUE)$name))
  
  # Check values are plausible IGBP codes
  sample_vals <- na.omit(terra::values(r500, mat=FALSE))
  if (length(sample_vals) > 0L) {
    val_range <- range(sample_vals)
    cat(sprintf("    Value range: %.0f to %.0f\n",
                val_range[1L], val_range[2L]))
  }
  
  # Create proportion layer for each RVF class
  band_list <- vector("list", length(rvf_classes))
  
  for (k in seq_along(rvf_classes)) {
    cls <- rvf_classes[k]
    
    # Binary: 1 = this class, 0 = other valid, NA = no data
    binary_r <- terra::ifel(
      is.na(r500), NA_real_,
      terra::ifel(r500 == cls, 1L, 0L)
    )
    
    # Aggregate 2x2 -> proportion using mean, excluding NA pixels
    prop_r        <- terra::aggregate(binary_r, fact=2L,
                                      fun="mean", na.rm=TRUE)
    names(prop_r) <- rvf_names[k]
    band_list[[k]] <- prop_r
  }
  
  # Stack all proportion bands
  r1k        <- terra::rast(band_list)
  names(r1k) <- rvf_names
  
  cat(sprintf("    Aggregated to: %d x %d pixels\n",
              terra::nrow(r1k), terra::ncol(r1k)))
  
  # Snap to topography grid
  r1k <- tryCatch({
    snapped        <- terra::resample(r1k, topography,
                                      method="bilinear")
    names(snapped) <- rvf_names
    cat(sprintf("    Snapped to topography grid: %d x %d\n",
                terra::nrow(snapped), terra::ncol(snapped)))
    snapped
  }, error = function(e) {
    warning(sprintf("Grid snap failed for %d: %s — using unsnapped",
                    year, e$message))
    r1k
  })
  
  # Clamp to [0,1]
  r1k <- terra::clamp(r1k, lower=0, upper=1, values=TRUE)
  
  # Sanity check: sample pixels and check proportions sum to <= 1
  set.seed(42L)
  samp_idx  <- sample(terra::ncell(r1k),
                      min(500L, terra::ncell(r1k)))
  samp_vals <- terra::values(r1k)[samp_idx, , drop=FALSE]
  non_na    <- !apply(is.na(samp_vals), 1L, all)
  if (sum(non_na) > 0L) {
    bad_rows <- sum(rowSums(samp_vals[non_na, ], na.rm=FALSE) > 1.001,
                    na.rm=TRUE)
    if (bad_rows > 0L)
      warning(sprintf(
        "Year %d: %d sampled pixels have proportions > 1.", year, bad_rows))
    else
      cat(sprintf("    Sanity check: proportions OK\n"))
  }
  
  # Save 1km proportion raster
  out_path <- file.path(
    out_dir,
    sprintf("Uganda_LC_1km_proportions_%d.tif", year)
  )
  terra::writeRaster(
    r1k, filename=out_path, overwrite=TRUE,
    datatype = "FLT4S",
    gdal     = c("COMPRESS=LZW", "TILED=YES")
  )
  cat(sprintf("    Saved: %s\n", basename(out_path)))
  
  out_path
}


# ── Main loop: process each year ──────────────────────────────────────────────
cat("Processing LC rasters...\n\n")

annual_lc_cache <- list()

for (f in seq_along(lc_raw_files)) {
  
  yr     <- lc_raw_years[f]
  yr_chr <- as.character(yr)
  
  # Check if 1km proportion file already exists (skip upscaling if so)
  out_path <- file.path(
    lc_dir,
    sprintf("Uganda_LC_1km_proportions_%d.tif", yr)
  )
  
  if (!file.exists(out_path)) {
    # Upscale from raw 500m MODIS
    out_path <- tryCatch(
      .upscale_lc_to_proportions(
        lc_500m_path = lc_raw_files[f],
        year         = yr,
        out_dir      = lc_dir,
        rvf_classes  = RVF_CLASSES,
        rvf_names    = RVF_CLASS_NAMES
      ),
      error = function(e) {
        cat(sprintf("  Year %d FAILED: %s\n\n", yr, e$message))
        NULL
      }
    )
    if (is.null(out_path)) next
    
  } else {
    cat(sprintf("  Year %d — 1km file exists, loading directly.\n", yr))
  }
  
  # Load 1km file into cache
  loaded_r <- tryCatch(
    terra::rast(out_path),
    error = function(e) {
      warning(sprintf("Cannot load %s: %s", out_path, e$message))
      NULL
    }
  )
  if (is.null(loaded_r)) next
  
  # Snap to topography if grids do not match
  grids_match <- isTRUE(all.equal(terra::res(loaded_r),
                                  terra::res(topography),
                                  tolerance=1e-6)) &&
    terra::nrow(loaded_r) == terra::nrow(topography) &&
    terra::ncol(loaded_r) == terra::ncol(topography)
  
  if (!grids_match) {
    cat(sprintf("  Year %d — snapping to topography grid...\n", yr))
    loaded_r <- tryCatch({
      snapped        <- terra::resample(loaded_r, topography,
                                        method="bilinear")
      names(snapped) <- RVF_CLASS_NAMES
      snapped
    }, error = function(e) {
      warning(sprintf("Snap failed for %d: %s", yr, e$message))
      loaded_r
    })
  }
  
  # Ensure layer names are correct
  if (!all(names(loaded_r) == RVF_CLASS_NAMES)) {
    if (terra::nlyr(loaded_r) == length(RVF_CLASS_NAMES)) {
      names(loaded_r) <- RVF_CLASS_NAMES
    } else {
      warning(sprintf(
        "Year %d: layer count mismatch (%d vs %d expected)",
        yr, terra::nlyr(loaded_r), length(RVF_CLASS_NAMES)))
    }
  }
  
  annual_lc_cache[[yr_chr]] <- loaded_r
}

cat("\n")


# ── Validate cache ────────────────────────────────────────────────────────────
loaded_years <- names(annual_lc_cache)[!sapply(annual_lc_cache, is.null)]

if (length(loaded_years) == 0L)
  stop("annual_lc_cache is empty — check LC files and paths.")

cat(sprintf("annual_lc_cache: %d year(s) — %s\n\n",
            length(loaded_years),
            paste(loaded_years, collapse=", ")))

# Coverage check
cat("RVF_CLASS_NAMES coverage:\n")
for (lyr in RVF_CLASS_NAMES) {
  n_yrs <- sum(sapply(annual_lc_cache, function(r)
    !is.null(r) && lyr %in% names(r)))
  status <- if (n_yrs == length(loaded_years)) "COMPLETE"
  else if (n_yrs == 0L) "MISSING"
  else "PARTIAL"
  cat(sprintf("  %-40s : %d/%d (%s)\n",
              lyr, n_yrs, length(loaded_years), status))
}
cat("\n")

# Spot-check first year mean proportions
yr1 <- loaded_years[1L]
r1  <- annual_lc_cache[[yr1]]
cat(sprintf("Spot-check mean proportions (%s):\n", yr1))
for (lyr in names(r1)) {
  m <- mean(terra::values(r1[[lyr]], mat=FALSE, na.rm=TRUE), na.rm=TRUE)
  cat(sprintf("  %-40s : %.4f\n", lyr, m))
}
cat("\n")

# Save coverage report
coverage_df <- data.frame(
  layer = RVF_CLASS_NAMES,
  years_found = sapply(RVF_CLASS_NAMES, function(lyr)
    sum(sapply(annual_lc_cache, function(r)
      !is.null(r) && lyr %in% names(r)))),
  total_years = length(loaded_years),
  stringsAsFactors = FALSE
)
coverage_df$status <- ifelse(
  coverage_df$years_found == coverage_df$total_years, "COMPLETE",
  ifelse(coverage_df$years_found == 0L, "MISSING", "PARTIAL"))

write.csv(coverage_df,
          file.path(dir_diagnostics, "lc_coverage_report.csv"),
          row.names=FALSE)

rm(list = intersect(c("lc_raw_files","lc_raw_years","ord",
                      "loaded_r","out_path","grids_match",
                      "samp_idx","samp_vals","non_na",
                      "coverage_df","yr","yr_chr","f"),
                    ls()))

.log("Section 1.3 complete — annual_lc_cache ready")

cat("===================================================\n")
cat("SECTION 1.3 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("Years in cache  : %d (%s)\n",
            length(loaded_years),
            paste(loaded_years, collapse=", ")))
cat(sprintf("Layers per year : %d\n",
            terra::nlyr(annual_lc_cache[[loaded_years[1L]]])))
cat("\nIMPORTANT: Delete any existing\n")
cat("Uganda_LC_1km_proportions_YYYY.tif files\n")
cat("before rerunning to force fresh upscaling.\n")
cat("\nProceed to section_1_4_lc_change_assessment.R\n\n")



############################################
# SECTION 1.4 — LC CHANGE ASSESSMENT
#              + MEAN LC RASTER
#
# REQUIRES:
#   section_0_variables.R
#   section_1_3_land_cover_processing.R
#
# PRODUCES:
#   LC_VARS_FOR_ATTRIBUTION — all common lc_
#     variables between the two years (no
#     threshold — any change is recorded)
#   diff_rasters[[lc_var]] — pixel-wise
#     difference rasters (year B minus year A)
#   mean_lc_raster — pixel-wise mean of each
#     LC variable across all available years
#   lc_change_statistics.csv
#   lc_change_ranked_barplot.png
#   spatial difference maps per variable
#   mean_LC_raster_YYYY_to_YYYY.tif
############################################

cat("===================================================\n")
cat("SECTION 1.4 — LC CHANGE ASSESSMENT & MEAN LC RASTER\n")
cat("===================================================\n\n")


# ── Guard ─────────────────────────────────────────────────────────────────────
required_objects <- c("annual_lc_cache", "LC_ATTR_YEAR_A", "LC_ATTR_YEAR_B",
                      "output_dir", "dir_diagnostics", "dir_figures",
                      ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L) {
  stop(paste0("Missing: ", paste(missing_obj, collapse = ", "),
              "\nRun sections 0, 0.1, 1.3 first."))
}

years_in_cache <- names(annual_lc_cache)

if (!LC_ATTR_YEAR_A %in% years_in_cache) {
  stop(sprintf(
    "LC_ATTR_YEAR_A ('%s') not in annual_lc_cache.\nAvailable: %s",
    LC_ATTR_YEAR_A, paste(sort(years_in_cache), collapse = ", ")
  ))
}
if (!LC_ATTR_YEAR_B %in% years_in_cache) {
  stop(sprintf(
    "LC_ATTR_YEAR_B ('%s') not in annual_lc_cache.\nAvailable: %s",
    LC_ATTR_YEAR_B, paste(sort(years_in_cache), collapse = ", ")
  ))
}

cat(sprintf("LC change assessment: %s vs %s\n\n",
            LC_ATTR_YEAR_A, LC_ATTR_YEAR_B))


# ============================================================
# 1.4.1  LOAD RASTERS FOR BOTH ATTRIBUTION YEARS
# ============================================================

lc_raster_A <- annual_lc_cache[[LC_ATTR_YEAR_A]]
lc_raster_B <- annual_lc_cache[[LC_ATTR_YEAR_B]]

cat(sprintf("%s: %d layer(s)\n", LC_ATTR_YEAR_A, terra::nlyr(lc_raster_A)))
cat(sprintf("%s: %d layer(s)\n\n", LC_ATTR_YEAR_B, terra::nlyr(lc_raster_B)))

lc_vars_common <- intersect(names(lc_raster_A), names(lc_raster_B))
lc_vars_only   <- lc_vars_common[grepl("^lc_", lc_vars_common)]

if (length(lc_vars_only) == 0L) {
  warning("No 'lc_' prefixed variables found — using all common variables.")
  lc_vars_only <- lc_vars_common
}

if (length(lc_vars_only) == 0L) {
  stop("No common LC variables between the two attribution years.")
}

cat(sprintf("Common lc_ variables: %d\n", length(lc_vars_only)))
cat(paste0("  ", lc_vars_only, collapse = "\n"), "\n\n")


# ============================================================
# 1.4.2  COMPUTE PIXEL-WISE CHANGE STATISTICS
# ============================================================

cat("Computing pixel-wise change statistics...\n\n")

change_stats <- data.frame(
  variable         = character(),
  mean_year_A      = numeric(),
  mean_year_B      = numeric(),
  mean_change      = numeric(),
  mean_abs_change  = numeric(),
  max_increase     = numeric(),
  max_decrease     = numeric(),
  pixels_increased = integer(),
  pixels_decreased = integer(),
  pixels_unchanged = integer(),
  stringsAsFactors = FALSE
)

diff_rasters <- list()

for (lc_var in lc_vars_only) {
  
  cat(sprintf("  %-40s", lc_var))
  
  layer_A <- lc_raster_A[[lc_var]]
  layer_B <- lc_raster_B[[lc_var]]
  
  if (!terra::compareGeom(layer_A, layer_B, stopOnError = FALSE)) {
    layer_B <- tryCatch(
      terra::resample(layer_B, layer_A, method = "bilinear"),
      error = function(e) {
        cat(sprintf(" RESAMPLE FAILED: %s\n", e$message))
        NULL
      }
    )
    if (is.null(layer_B)) next
  }
  
  diff_layer <- layer_B - layer_A
  names(diff_layer) <- paste0(lc_var, "_change_",
                              LC_ATTR_YEAR_B, "_vs_", LC_ATTR_YEAR_A)
  diff_rasters[[lc_var]] <- diff_layer
  
  diff_vals <- terra::values(diff_layer, mat = FALSE, na.rm = TRUE)
  
  if (length(diff_vals) == 0L) {
    cat(" all NA — skipped\n")
    next
  }
  
  thresh <- 1e-6
  
  change_stats <- rbind(change_stats, data.frame(
    variable         = lc_var,
    mean_year_A      = mean(terra::values(layer_A, na.rm = TRUE), na.rm = TRUE),
    mean_year_B      = mean(terra::values(layer_B, na.rm = TRUE), na.rm = TRUE),
    mean_change      = mean(diff_vals, na.rm = TRUE),
    mean_abs_change  = mean(abs(diff_vals), na.rm = TRUE),
    max_increase     = max(diff_vals, na.rm = TRUE),
    max_decrease     = min(diff_vals, na.rm = TRUE),
    pixels_increased = sum(diff_vals >  thresh, na.rm = TRUE),
    pixels_decreased = sum(diff_vals < -thresh, na.rm = TRUE),
    pixels_unchanged = sum(abs(diff_vals) <= thresh, na.rm = TRUE),
    stringsAsFactors = FALSE
  ))
  
  cat(sprintf(" mean|change|=%.8f\n",
              change_stats$mean_abs_change[nrow(change_stats)]))
}

cat(sprintf("\nStatistics computed for %d variables.\n\n", nrow(change_stats)))

change_stats <- change_stats[order(-change_stats$mean_abs_change), ]


# ============================================================
# 1.4.3  DIAGNOSTIC PRINTOUT — ALL RAW VALUES
# ============================================================

cat("Raw mean absolute change (all variables — no threshold applied):\n")
for (i in seq_len(nrow(change_stats))) {
  direction <- if (change_stats$mean_change[i] > 1e-8) "increase"
  else if (change_stats$mean_change[i] < -1e-8) "decrease"
  else "negligible"
  cat(sprintf("  %2d. %-40s : %.8f (%s)\n",
              i,
              change_stats$variable[i],
              change_stats$mean_abs_change[i],
              direction))
}
cat("\n")


# ============================================================
# 1.4.4  SET LC_VARS_FOR_ATTRIBUTION
#         All common lc_ variables included — no threshold.
#         Any change, however small, is recorded.
# ============================================================

LC_VARS_FOR_ATTRIBUTION <- change_stats$variable

cat(sprintf("LC_VARS_FOR_ATTRIBUTION set to ALL %d common variables.\n\n",
            length(LC_VARS_FOR_ATTRIBUTION)))


# ============================================================
# 1.4.5  SAVE STATISTICS CSV
# ============================================================

cs_out           <- change_stats
num_cols         <- sapply(cs_out, is.numeric)
cs_out[num_cols] <- lapply(cs_out[num_cols], function(x) round(x, 8))

stats_csv <- file.path(dir_diagnostics, "lc_change_statistics.csv")
write.csv(cs_out, stats_csv, row.names = FALSE)
cat(sprintf("Statistics CSV saved:\n  %s\n\n", stats_csv))


# ============================================================
# 1.4.6  RANKED BAR CHART
#         All variables shown, coloured by direction of change.
# ============================================================

cat("Creating ranked bar chart...\n")

tryCatch({
  
  pd            <- change_stats
  pd$variable   <- factor(pd$variable, levels = rev(pd$variable))
  pd$direction  <- ifelse(pd$mean_change >  1e-8, "Increase",
                          ifelse(pd$mean_change < -1e-8, "Decrease", "Negligible"))
  
  p_bar <- ggplot2::ggplot(pd,
                           ggplot2::aes(x = mean_abs_change, y = variable,
                                        fill = direction)) +
    ggplot2::geom_col(width = 0.7) +
    ggplot2::scale_fill_manual(
      values = c("Increase"   = "#E74C3C",
                 "Decrease"   = "#3498DB",
                 "Negligible" = "#95A5A6"),
      name = "Direction of change"
    ) +
    ggplot2::labs(
      title    = sprintf("LC Change Magnitude: %s vs %s",
                         LC_ATTR_YEAR_A, LC_ATTR_YEAR_B),
      subtitle = "All variables shown — no threshold applied",
      x        = "Mean Absolute Change (proportion)",
      y        = "Land Cover Variable"
    ) +
    ggplot2::theme_minimal() +
    ggplot2::theme(
      plot.title         = ggplot2::element_text(size = 14, face = "bold"),
      plot.subtitle      = ggplot2::element_text(size = 11, color = "grey40"),
      panel.grid.major.y = ggplot2::element_blank(),
      panel.grid.minor   = ggplot2::element_blank(),
      legend.position    = "bottom"
    )
  
  bar_file <- file.path(dir_diagnostics, "lc_change_ranked_barplot.png")
  ggplot2::ggsave(bar_file, p_bar, width = 12, height = 8, dpi = 300)
  cat(sprintf("Bar chart saved:\n  %s\n\n", bar_file))
  
}, error = function(e) {
  cat(sprintf("Bar chart failed: %s\n\n", e$message))
})


# ============================================================
# 1.4.7  SPATIAL DIFFERENCE MAPS (all variables)
# ============================================================

cat("Creating spatial difference maps...\n")

div_pal <- colorRampPalette(
  c("#2166AC","#4393C3","#92C5DE","#D1E5F0",
    "#FFFFFF",
    "#FDDBC7","#F4A582","#D6604D","#B2182B"))(100)

for (var_name in names(diff_rasters)) {
  
  tryCatch({
    
    map_file <- file.path(
      dir_diagnostics,
      sprintf("lc_change_spatial_%s.png", var_name)
    )
    
    png(map_file, width = 2400, height = 1800, res = 300)
    terra::plot(
      diff_rasters[[var_name]],
      main = sprintf("%s\nChange %s to %s",
                     gsub("lc_", "", var_name),
                     LC_ATTR_YEAR_A, LC_ATTR_YEAR_B),
      col  = div_pal,
      axes = FALSE,
      box  = FALSE
    )
    dev.off()
    
  }, error = function(e) {
    if (dev.cur() > 1L) dev.off()
    cat(sprintf("  Map failed for %s: %s\n", var_name, e$message))
  })
}

cat(sprintf("Spatial maps saved for %d variables.\n\n",
            length(diff_rasters)))


# ============================================================
# 1.4.8  MEAN LC RASTER (pixel-wise mean across all years)
# ============================================================

cat("---------------------------------------------------\n")
cat("1.4.8  MEAN LC RASTER\n")
cat("---------------------------------------------------\n\n")

available_years <- sort(names(annual_lc_cache))
cat(sprintf("Computing mean across %d years: %s\n\n",
            length(available_years),
            paste(available_years, collapse = ", ")))

all_var_names <- Reduce(intersect, lapply(annual_lc_cache, names))

if (length(all_var_names) == 0L) {
  stop("No common variables across all years in annual_lc_cache.")
}

cat(sprintf("Common variables across all years: %d\n\n", length(all_var_names)))

ref_yr     <- available_years[1L]
ref_raster <- annual_lc_cache[[ref_yr]][[1L]]

mean_layers <- list()

for (var_name in all_var_names) {
  
  cat(sprintf("  Averaging %s...\n", var_name))
  
  var_layers <- lapply(available_years, function(yr) {
    
    r_yr      <- annual_lc_cache[[yr]]
    var_layer <- r_yr[[var_name]]
    
    if (!terra::compareGeom(var_layer, ref_raster, stopOnError = FALSE)) {
      var_layer <- tryCatch(
        terra::resample(var_layer, ref_raster, method = "bilinear"),
        error = function(e) {
          warning(sprintf("Resample failed for %s year %s: %s",
                          var_name, yr, e$message))
          NULL
        }
      )
    }
    var_layer
  })
  
  var_layers <- var_layers[!sapply(var_layers, is.null)]
  
  if (length(var_layers) == 0L) {
    warning(sprintf("No valid layers for %s — skipped", var_name))
    next
  }
  
  mean_layer <- if (length(var_layers) == 1L) {
    var_layers[[1L]]
  } else {
    mean(terra::rast(var_layers), na.rm = TRUE)
  }
  
  names(mean_layer)          <- var_name
  mean_layers[[var_name]]    <- mean_layer
}

if (length(mean_layers) == 0L) {
  stop("No mean layers could be computed.")
}

mean_lc_raster <- terra::rast(mean_layers)

cat(sprintf("\nmean_lc_raster: %d layers\n", terra::nlyr(mean_lc_raster)))


# ── Save mean LC raster as GeoTIFF ───────────────────────────────────────────
first_year  <- min(available_years)
last_year   <- max(available_years)
mean_tif    <- file.path(
  output_dir,
  sprintf("mean_LC_raster_%s_to_%s.tif", first_year, last_year)
)

terra::writeRaster(
  mean_lc_raster,
  mean_tif,
  filetype  = "GTiff",
  gdal      = c("COMPRESS=LZW"),
  overwrite = TRUE
)

file_mb <- round(file.size(mean_tif) / 1024 / 1024, 2)
cat(sprintf("mean_lc_raster saved (%.2f MB):\n  %s\n\n", file_mb, mean_tif))


# ── Validate mean LC raster ───────────────────────────────────────────────────
cat("Validation — value ranges for mean_lc_raster:\n")
for (lyr_name in names(mean_lc_raster)) {
  vals    <- terra::values(mean_lc_raster[[lyr_name]],
                           mat = FALSE, na.rm = TRUE)
  val_min <- round(min(vals, na.rm = TRUE), 4)
  val_max <- round(max(vals, na.rm = TRUE), 4)
  status  <- if (val_min >= 0 && val_max <= 1) "OK" else "OUT OF [0,1]"
  cat(sprintf("  %-40s : [%.4f, %.4f]  %s\n",
              lyr_name, val_min, val_max, status))
}
cat("\n")

rm(cs_out, pd, diff_layer, layer_A, layer_B, diff_vals,
   var_layers, mean_layer, mean_layers)


.log("Section 1.4 complete — LC_VARS_FOR_ATTRIBUTION, diff_rasters, mean_lc_raster ready")


# ============================================================
# SUMMARY
# ============================================================

cat("===================================================\n")
cat("SECTION 1.4 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("LC_VARS_FOR_ATTRIBUTION  : %d variables (all, no threshold)\n",
            length(LC_VARS_FOR_ATTRIBUTION)))
cat(sprintf("diff_rasters             : %d difference rasters\n",
            length(diff_rasters)))


cat(sprintf("mean_lc_raster           : %d layers (%s to %s)\n",
            terra::nlyr(mean_lc_raster), first_year, last_year))

cat("\nProceed to section_1_5_occurrence_extraction.R\n\n")




############################################
# SECTION 1.5 — OCCURRENCE EXTRACTION
#
# REQUIRES: 0, 0.1, 0.2, 1.0, 1.1, 1.2, 1.3
#
# PRODUCES: sdm_points_df — presence records
#           with all candidate variables
#
# EDIT (DLNM retired → direct lags):
#   - Anomaly computation, extraction, guard and
#     output columns removed.
#   - .ex1() single-layer extractor retained (it is
#     used by the lag extraction loop).
#   - ndvi_lag1-3 and tmin_c_lag1-3 now written to
#     row_df (they were already computed in lag_vals
#     but previously discarded at assembly).
############################################

cat("===================================================\n")
cat("SECTION 1.5 — OCCURRENCE EXTRACTION\n")
cat("===================================================\n\n")

required_objects <- c("presence_data", "monthly_weather_cache",
                      "yearmonth_weather_cache", "clim_means",
                      "annual_lc_cache", "topography", "ruminant_density",
                      "RVF_CLASS_NAMES", "ANOMALY_VARS", "LAG_VARS",
                      ".get_ym_raster", ".compute_anomaly",
                      ".get_lag_raster", "output_dir")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

valid_months <- which(!sapply(monthly_weather_cache, is.null))


# ============================================================
# MONTH LOOKUP
# ============================================================

month_lookup <- c(
  "january"=1L,"february"=2L,"march"=3L,"april"=4L,"may"=5L,
  "june"=6L,"july"=7L,"august"=8L,"september"=9L,"october"=10L,
  "november"=11L,"december"=12L,
  "jan"=1L,"feb"=2L,"mar"=3L,"apr"=4L,"jun"=6L,"jul"=7L,"aug"=8L,
  "sep"=9L,"sept"=9L,"oct"=10L,"nov"=11L,"dec"=12L,"decemver"=12L,
  "1"=1L,"2"=2L,"3"=3L,"4"=4L,"5"=5L,"6"=6L,
  "7"=7L,"8"=8L,"9"=9L,"10"=10L,"11"=11L,"12"=12L
)

presence_data$month_clean <- tolower(trimws(
  gsub("[[:punct:]]", "", as.character(presence_data$month))))
presence_data$month_num <- as.integer(
  month_lookup[presence_data$month_clean])

bad_months <- unique(presence_data$month_clean[
  is.na(presence_data$month_num)])
if (length(bad_months) > 0L)
  cat("Unrecognised month strings:", paste(bad_months, collapse=", "), "\n\n")


# ============================================================
# BATCH STATIC EXTRACTIONS
# ============================================================

all_coords           <- as.matrix(presence_data[, c("lon","lat")])
colnames(all_coords) <- c("x","y")

topo_batch <- terra::extract(topography, all_coords)
rd_batch   <- terra::extract(ruminant_density, all_coords)


# ============================================================
# PER-POINT EXTRACTION LOOP
# ============================================================

extracted   <- list()
n_ok        <- 0L
n_fail      <- 0L
n_yearspec  <- 0L
n_clim_fb   <- 0L

cat(sprintf("Extracting variables for %d occurrence points...\n\n",
            nrow(presence_data)))

for (i in seq_len(nrow(presence_data))) {
  
  if (i %% 50L == 0L) cat(sprintf("  %d / %d\n", i, nrow(presence_data)))
  
  pt        <- presence_data[i, ]
  m         <- pt$month_num
  yr_chr    <- as.character(pt$year)
  cm        <- matrix(c(pt$lon, pt$lat), ncol=2L)
  colnames(cm) <- c("x","y")
  
  if (is.na(m)) { n_fail <- n_fail + 1L; next }
  
  # ── Select weather raster ──────────────────────────────────────────────────
  wx <- .get_ym_raster(yearmonth_weather_cache, yr_chr, m)
  if (!is.null(wx)) { n_yearspec <- n_yearspec + 1L
  } else {
    wx <- monthly_weather_cache[[m]]
    if (!is.null(wx)) n_clim_fb <- n_clim_fb + 1L
  }
  if (is.null(wx)) { n_fail <- n_fail + 1L; next }
  
  # ── Static ─────────────────────────────────────────────────────────────────
  slope_deg        <- as.numeric(topo_batch[i, "slope_deg"])
  aspect_deg       <- as.numeric(topo_batch[i, "aspect_deg"])
  ruminant_dens    <- as.numeric(rd_batch[i, "ruminant_density"])
  
  if (any(is.na(c(slope_deg, aspect_deg)))) { n_fail <- n_fail+1L; next }
  if (is.na(ruminant_dens)) ruminant_dens <- 0
  
  # ── Raw weather (lag 0) ─────────────────────────────────────────────────────
  wx_ex   <- tryCatch(terra::extract(wx, cm), error=function(e) NULL)
  if (is.null(wx_ex) || nrow(wx_ex)==0L) { n_fail <- n_fail+1L; next }
  
  .wv <- function(col) if (col %in% names(wx_ex))
    as.numeric(wx_ex[1L, col]) else NA_real_
  
  tmin_c    <- .wv("tmin_c")
  tmean_c   <- .wv("tmean_c")
  precip_mm <- .wv("precip_mm")
  NDVI_raw  <- .wv("NDVI")
  MNDWI_raw <- .wv("MNDWI")
  
  # ── Single-layer raster extractor (used by lag extraction) ──────────────────
  .ex1 <- function(r) {
    ex <- tryCatch(terra::extract(r, cm), error=function(e) NULL)
    if (is.null(ex) || nrow(ex)==0L) return(NA_real_)
    lname <- names(ex)[names(ex) != "ID"][1L]
    as.numeric(ex[1L, lname])
  }
  
  # ── Lags (precip, MNDWI, NDVI, tmin_c × lag1-3) ──────────────────────────────
  lag_vals <- list()
  lag_ok   <- TRUE
  
  for (lv in LAG_VARS) {
    for (ls in 1:3) {
      lag_r <- .get_lag_raster(yr_chr, m, ls, lv)
      if (is.null(lag_r)) { lag_ok <- FALSE; break }
      lag_vals[[paste0(tolower(lv), "_lag", ls)]] <- .ex1(lag_r)
    }
    if (!lag_ok) break
  }
  
  if (!lag_ok || any(is.na(unlist(lag_vals)))) {
    n_fail <- n_fail + 1L; next }
  
  # ── Land cover ─────────────────────────────────────────────────────────────
  lc_r <- annual_lc_cache[[yr_chr]]
  if (is.null(lc_r)) { n_fail <- n_fail + 1L; next }
  
  lc_ex <- tryCatch(terra::extract(lc_r, cm), error=function(e) NULL)
  if (is.null(lc_ex) || nrow(lc_ex)==0L) { n_fail <- n_fail+1L; next }
  
  lc_vals <- tryCatch(
    as.numeric(lc_ex[1L, RVF_CLASS_NAMES]),
    error=function(e) rep(NA_real_, length(RVF_CLASS_NAMES)))
  if (any(is.na(lc_vals))) { n_fail <- n_fail+1L; next }
  
  # ── Assemble row ───────────────────────────────────────────────────────────
  lc_list          <- as.list(lc_vals)
  names(lc_list)   <- RVF_CLASS_NAMES
  
  row_df <- data.frame(
    point_id       = pt$point_id,
    lon            = pt$lon,
    lat            = pt$lat,
    year           = pt$year,
    month_num      = as.integer(m),
    slope_deg      = slope_deg,
    aspect_deg     = aspect_deg,
    tmin_c         = tmin_c,         # lag 0
    tmean_c        = tmean_c,        # lag 0
    precip_mm      = precip_mm,      # lag 0
    NDVI           = NDVI_raw,       # lag 0
    MNDWI          = MNDWI_raw,      # lag 0
    precip_lag1    = lag_vals[["precip_lag1"]],
    precip_lag2    = lag_vals[["precip_lag2"]],
    precip_lag3    = lag_vals[["precip_lag3"]],
    ndvi_lag1      = lag_vals[["ndvi_lag1"]],
    ndvi_lag2      = lag_vals[["ndvi_lag2"]],
    ndvi_lag3      = lag_vals[["ndvi_lag3"]],
    mndwi_lag1     = lag_vals[["mndwi_lag1"]],
    mndwi_lag2     = lag_vals[["mndwi_lag2"]],
    mndwi_lag3     = lag_vals[["mndwi_lag3"]],
    tmin_c_lag1    = lag_vals[["tmin_c_lag1"]],
    tmin_c_lag2    = lag_vals[["tmin_c_lag2"]],
    tmin_c_lag3    = lag_vals[["tmin_c_lag3"]],
    ruminant_density = ruminant_dens,
    pa             = 1L,
    stringsAsFactors = FALSE
  )
  
  row_df <- cbind(row_df, as.data.frame(lc_list,
                                        stringsAsFactors = FALSE))
  extracted[[length(extracted) + 1L]] <- row_df
  n_ok <- n_ok + 1L
}

cat(sprintf("\nExtraction complete:\n"))
cat(sprintf("  Successful        : %d\n", n_ok))
cat(sprintf("  Failed / skipped  : %d\n", n_fail))
cat(sprintf("  Year-specific wx  : %d\n", n_yearspec))
cat(sprintf("  Climatological fb : %d\n\n", n_clim_fb))

if (n_ok == 0L)
  stop("No occurrences extracted. Check caches and input data.")

sdm_points_df <- dplyr::bind_rows(extracted)

presence_data$month_clean <- NULL
presence_data$month_num   <- NULL

write.csv(sdm_points_df,
          file.path(output_dir, "occurrence_data_with_variables.csv"),
          row.names = FALSE)
saveRDS(sdm_points_df,
        file.path(output_dir, "occurrence_data_with_variables.rds"))

.log("Section 1.5 complete")

cat("===================================================\n")
cat("SECTION 1.5 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("sdm_points_df : %d rows x %d columns\n",
            nrow(sdm_points_df), ncol(sdm_points_df)))
cat("\nProceed to section_1_6_pa_generation.R\n\n")





############################################
# SECTION 1.6 — PSEUDO-ABSENCE GENERATION
#
# STRATEGY:
#   Random points inside 50-100km doughnut
#   zone clipped to Uganda. Thinning distance
#   is set dynamically based on zone area and
#   target PA count so the target is always
#   geometrically achievable. Exact 1:5 ratio
#   enforced after thinning.
#
# REQUIRES: 0, 1.2, 1.5
# PRODUCES: pseudo_absence_sf
############################################

cat("===================================================\n")
cat("SECTION 1.6 — PSEUDO-ABSENCE GENERATION\n")
cat("===================================================\n\n")

required_objects <- c("sdm_points_df", "topography",
                      "PA_MIN_DIST_M", "PA_MAX_DIST_M",
                      "PA_RATIO", "UTM_CRS", "GLOBAL_SEED")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

n_presence <- nrow(sdm_points_df)
n_target   <- n_presence * PA_RATIO

cat(sprintf("Presence points  : %d\n", n_presence))
cat(sprintf("PA ratio         : 1:%d\n", PA_RATIO))
cat(sprintf("Target PA count  : %d\n\n", n_target))

# ── Convert presences to UTM ──────────────────────────────────────────────────
presence_sf  <- sf::st_as_sf(sdm_points_df,
                             coords = c("lon","lat"), crs = 4326L)
presence_utm <- sf::st_transform(presence_sf, crs = UTM_CRS)

# ── Uganda boundary from topography ──────────────────────────────────────────
uganda_poly  <- terra::as.polygons(topography[[1L]] > -Inf, dissolve = TRUE)
uganda_sf    <- sf::st_as_sf(uganda_poly) |>
  sf::st_transform(crs = UTM_CRS)
uganda_union <- sf::st_union(uganda_sf)

# ── Doughnut zone ─────────────────────────────────────────────────────────────
pres_union  <- sf::st_union(presence_utm)
outer_buf   <- sf::st_buffer(pres_union, PA_MAX_DIST_M)
inner_buf   <- sf::st_buffer(pres_union, PA_MIN_DIST_M)
doughnut    <- sf::st_difference(outer_buf, inner_buf)
target_zone <- sf::st_intersection(doughnut, uganda_union)

if (sf::st_is_empty(target_zone))
  stop("Doughnut zone is empty — check PA distance parameters.")

# ── Compute zone area and set thinning distance dynamically ──────────────────
# Each retained point excludes a circle of radius r from further selection.
# Hexagonal packing efficiency ~0.9069 gives the theoretical maximum points:
#   max_points = zone_area * 0.9069 / (pi * r^2)
# We solve for r given n_target with a 0.7 safety factor:
#   r = sqrt(zone_area * 0.9069 * 0.7 / (pi * n_target))

zone_area_m2  <- as.numeric(sf::st_area(target_zone))
zone_area_km2 <- zone_area_m2 / 1e6

cat(sprintf("Doughnut zone area : %.1f km²\n", zone_area_km2))

# Theoretical max points at 1m spacing (essentially unconstrained)
# Dynamic thinning radius in metres
thin_r_m <- sqrt((zone_area_m2 * 0.9069 * 0.7) / (pi * n_target))
thin_r_m <- floor(thin_r_m)   # Round down to be conservative

# Enforce a minimum of 500m and maximum of 5000m
thin_r_m <- max(500L,  thin_r_m)
thin_r_m <- min(5000L, thin_r_m)

# Theoretical maximum at this thinning distance
max_theoretical <- floor(zone_area_m2 * 0.9069 /
                           (pi * thin_r_m^2))

cat(sprintf("Dynamic thin dist  : %d m\n", thin_r_m))
cat(sprintf("Theoretical max PA : %d (target: %d)\n\n",
            max_theoretical, n_target))

if (max_theoretical < n_target) {
  warning(sprintf(
    paste0("Theoretical maximum (%d) is less than target (%d) ",
           "even at minimum thinning distance.\n",
           "All available points will be used and ratio will be ",
           "less than 1:%d."),
    max_theoretical, n_target, PA_RATIO
  ))
}

# ── Generate random candidate points (large oversample) ───────────────────────
# Generate 20x the target to ensure enough survive distance filter and thinning
n_generate <- min(n_target * 20L, 500000L)

set.seed(GLOBAL_SEED)
candidates <- sf::st_as_sf(
  sf::st_sample(target_zone, size = n_generate, type = "random"))

cat(sprintf("Candidates generated  : %d\n", nrow(candidates)))

# ── Distance filter: keep only points 50-100km from nearest presence ──────────
dist_mat  <- sf::st_distance(candidates, presence_utm)
min_dists <- apply(dist_mat, 1L, min, na.rm = TRUE)
in_range  <- as.numeric(min_dists) >= PA_MIN_DIST_M &
  as.numeric(min_dists) <= PA_MAX_DIST_M

candidates_filtered <- candidates[in_range, ]
cat(sprintf("After distance filter : %d\n", nrow(candidates_filtered)))

if (nrow(candidates_filtered) == 0L)
  stop("No candidates survive distance filter. Check PA_MIN/MAX_DIST_M.")

if (nrow(candidates_filtered) < n_target) {
  warning(sprintf(
    paste0("Only %d candidates survive distance filter (target %d).\n",
           "Consider increasing n_generate or widening PA_MAX_DIST_M."),
    nrow(candidates_filtered), n_target
  ))
}

# ── Spatial thinning with fixed index tracker ─────────────────────────────────
# Randomise order first so thinning is not spatially biased
set.seed(GLOBAL_SEED)
rand_order  <- sample(nrow(candidates_filtered))
cands_thin  <- candidates_filtered[rand_order, ]
coords_utm  <- sf::st_coordinates(cands_thin)
kept_idx    <- integer(0)

cat(sprintf("Thinning at %d m spacing...\n", thin_r_m))

for (i in seq_len(nrow(cands_thin))) {
  
  if (length(kept_idx) == 0L) {
    kept_idx <- c(kept_idx, i)
    next
  }
  
  kept_coords <- coords_utm[kept_idx, , drop = FALSE]
  dists       <- sqrt((kept_coords[, 1L] - coords_utm[i, 1L])^2 +
                        (kept_coords[, 2L] - coords_utm[i, 2L])^2)
  
  if (min(dists) >= thin_r_m)
    kept_idx <- c(kept_idx, i)
}

thinned_pa <- cands_thin[kept_idx, ]
cat(sprintf("After thinning        : %d\n", nrow(thinned_pa)))

# ── Enforce exact ratio ───────────────────────────────────────────────────────
if (nrow(thinned_pa) >= n_target) {
  
  set.seed(GLOBAL_SEED)
  final_pa <- thinned_pa[sample(nrow(thinned_pa), n_target), ]
  cat(sprintf("Sampled to exact target: %d\n", n_target))
  cat(sprintf("Exact ratio 1:%d        : CONFIRMED\n\n", PA_RATIO))
  
} else {
  
  final_pa     <- thinned_pa
  actual_ratio <- round(nrow(final_pa) / n_presence, 2)
  
  warning(sprintf(
    paste0("Only %d PAs achieved (target %d, ratio 1:%.2f).\n",
           "Zone area or thinning distance limits further points.\n",
           "Proceeding with available points."),
    nrow(final_pa), n_target, actual_ratio
  ))
  
  cat(sprintf("WARNING: achieved ratio 1:%.2f (target 1:%d)\n\n",
              actual_ratio, PA_RATIO))
}

# ── Build pseudo_absence_sf ───────────────────────────────────────────────────
final_pa_wgs <- sf::st_transform(final_pa, crs = 4326L)
pa_coords    <- sf::st_coordinates(final_pa_wgs)

pseudo_absence_sf <- sf::st_as_sf(
  data.frame(
    lon       = pa_coords[, 1L],
    lat       = pa_coords[, 2L],
    pseudo_id = seq_len(nrow(pa_coords))
  ),
  coords = c("lon","lat"), crs = 4326L, remove = FALSE
)

.log("Section 1.6 complete")

cat("===================================================\n")
cat("SECTION 1.6 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("pseudo_absence_sf : %d points\n",  nrow(pseudo_absence_sf)))
cat(sprintf("presence count    : %d\n",          n_presence))
cat(sprintf("achieved ratio    : 1:%.2f\n\n",
            nrow(pseudo_absence_sf) / n_presence))
cat("\nProceed to section 1.7 below\n\n")





############################################
# SECTION 1.7 — PSEUDO-ABSENCE EXTRACTION
#
# CHANGE FROM PREVIOUS VERSION:
#   Temporal assignment (year/month) is now
#   done by RANDOM occurrence assignment
#   at exact 1:PA_RATIO, not by nearest
#   spatial feature.
#
#   Each occurrence is randomly assigned
#   exactly PA_RATIO PAs. Those PAs inherit
#   the occurrence's year/month AND an
#   occurrence_id linking them back.
#
#   This enables clean temporal splitting:
#   training PAs = PAs linked to training
#   occurrences; test PAs = PAs linked to
#   test occurrences.
#
# EDIT (DLNM retired → direct lags):
#   - Anomaly computation, extraction, guard and
#     output columns removed.
#   - .ex1() retained (used by lag extraction).
#   - ndvi_lag1-3 and tmin_c_lag1-3 now written to
#     row_df (previously computed in lag_vals but
#     discarded at assembly).
#
# REQUIRES: 1.6 + all caches from 1.1-1.3
# PRODUCES: pseudo_data_all
#   (with occurrence_id column)
############################################

cat("===================================================\n")
cat("SECTION 1.7 — PSEUDO-ABSENCE EXTRACTION\n")
cat("===================================================\n\n")

required_objects <- c("pseudo_absence_sf", "presence_sf", "sdm_points_df",
                      "monthly_weather_cache", "yearmonth_weather_cache",
                      "clim_means", "annual_lc_cache", "topography",
                      "ruminant_density", "RVF_CLASS_NAMES", "LAG_VARS",
                      ".get_ym_raster", ".compute_anomaly",
                      ".get_lag_raster", "UTM_CRS", "PA_RATIO",
                      "GLOBAL_SEED", "output_dir")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

n_pa       <- nrow(pseudo_absence_sf)
n_pres     <- nrow(sdm_points_df)
n_target   <- n_pres * PA_RATIO

cat(sprintf("Presences         : %d\n", n_pres))
cat(sprintf("PA_RATIO          : 1:%d\n", PA_RATIO))
cat(sprintf("PAs available     : %d\n", n_pa))
cat(sprintf("PAs needed (1:%d) : %d\n\n", PA_RATIO, n_target))

# ── Verify PA count is sufficient ────────────────────────────────────────────
if (n_pa < n_target) {
  warning(sprintf(
    paste0("Only %d PAs available but %d needed for exact 1:%d ratio.\n",
           "All %d PAs will be used — ratio will be 1:%.2f."),
    n_pa, n_target, PA_RATIO, n_pa, n_pa / n_pres))
  n_assign <- n_pa
} else {
  n_assign <- n_target
}

# ── Random occurrence assignment ──────────────────────────────────────────────
# Each occurrence is assigned exactly PA_RATIO PAs randomly.
# If n_assign < n_target (insufficient PAs), distribute as evenly
# as possible. Each PA gets one occurrence_id.
#
# Method:
#   1. Shuffle the PA indices randomly
#   2. Assign shuffled PAs to occurrences in round-robin blocks
#      of PA_RATIO
#   3. Any remainder PAs (when n_pa is not divisible by n_pres)
#      are assigned to randomly selected occurrences

cat("Assigning PAs to occurrences randomly...\n")
set.seed(GLOBAL_SEED)

# Shuffle all PA indices
pa_shuffled <- sample(seq_len(n_pa))

# Build occurrence_id vector for each PA
# Each block of PA_RATIO consecutive shuffled PAs → one occurrence
occurrence_assignment <- integer(n_pa)

if (n_pa >= n_target) {
  # Enough PAs — assign exactly PA_RATIO per occurrence
  # First n_target PAs get assigned; remainder discarded via subsetting later
  for (occ_idx in seq_len(n_pres)) {
    pa_block <- pa_shuffled[((occ_idx - 1L) * PA_RATIO + 1L):
                              (occ_idx * PA_RATIO)]
    occurrence_assignment[pa_block] <- occ_idx
  }
  # PAs beyond n_target get assignment 0 (will be excluded)
  if (n_pa > n_target) {
    extra <- pa_shuffled[(n_target + 1L):n_pa]
    occurrence_assignment[extra] <- 0L
  }
} else {
  # Fewer PAs than target — distribute as evenly as possible
  base_per_occ  <- floor(n_pa / n_pres)
  remainder     <- n_pa - base_per_occ * n_pres
  # First 'remainder' occurrences get base+1, rest get base
  counts        <- c(rep(base_per_occ + 1L, remainder),
                     rep(base_per_occ,       n_pres - remainder))
  pos <- 1L
  for (occ_idx in seq_len(n_pres)) {
    n_this <- counts[occ_idx]
    if (n_this == 0L) next
    pa_block <- pa_shuffled[pos:(pos + n_this - 1L)]
    occurrence_assignment[pa_block] <- occ_idx
    pos <- pos + n_this
  }
}

# Build pseudo_temporal with occurrence_id and inherited year/month
# Only keep PAs with valid occurrence assignment (occurrence_id > 0)
valid_assign <- occurrence_assignment > 0L

pseudo_temporal <- data.frame(
  pseudo_id     = pseudo_absence_sf$pseudo_id,
  lon           = pseudo_absence_sf$lon,
  lat           = pseudo_absence_sf$lat,
  occurrence_id = occurrence_assignment,
  month_num     = ifelse(valid_assign,
                         sdm_points_df$month_num[
                           pmax(1L, occurrence_assignment)],
                         NA_integer_),
  year          = ifelse(valid_assign,
                         sdm_points_df$year[
                           pmax(1L, occurrence_assignment)],
                         NA_integer_),
  stringsAsFactors = FALSE
)

# Keep only assigned PAs
pseudo_temporal <- pseudo_temporal[valid_assign, ]

# Verify assignment distribution
assign_counts <- table(pseudo_temporal$occurrence_id)
cat(sprintf("PAs assigned      : %d\n", nrow(pseudo_temporal)))
cat(sprintf("PAs per occurrence: min=%d  max=%d  mean=%.1f\n",
            min(assign_counts),
            max(assign_counts),
            mean(assign_counts)))

n_na_months <- sum(is.na(pseudo_temporal$month_num))
if (n_na_months > 0L)
  cat(sprintf("WARNING: %d PAs have NA month — will be skipped.\n",
              n_na_months))

# Verify year/month distribution matches occurrence distribution
cat("\nYear distribution of assigned PAs:\n")
print(table(pseudo_temporal$year))
cat("\n")

# ── Batch static extractions ──────────────────────────────────────────────────
pa_coords_mat           <- as.matrix(pseudo_temporal[, c("lon","lat")])
colnames(pa_coords_mat) <- c("x","y")
topo_batch_pa <- terra::extract(topography,       pa_coords_mat)
rd_batch_pa   <- terra::extract(ruminant_density, pa_coords_mat)

# ── Per-point loop ────────────────────────────────────────────────────────────
extracted_pa <- list()
n_ok_pa  <- 0L; n_fail_pa <- 0L
n_ys_pa  <- 0L; n_fb_pa   <- 0L

cat(sprintf("Extracting for %d pseudo-absences...\n\n",
            nrow(pseudo_temporal)))

for (i in seq_len(nrow(pseudo_temporal))) {
  
  if (i %% 100L == 0L) cat(sprintf("  %d / %d\n", i, nrow(pseudo_temporal)))
  
  pt     <- pseudo_temporal[i, ]
  m      <- pt$month_num
  yr_chr <- as.character(pt$year)
  cm     <- matrix(c(pt$lon, pt$lat), ncol = 2L)
  colnames(cm) <- c("x","y")
  
  if (is.na(m)) { n_fail_pa <- n_fail_pa + 1L; next }
  
  wx <- .get_ym_raster(yearmonth_weather_cache, yr_chr, m)
  if (!is.null(wx)) { n_ys_pa <- n_ys_pa + 1L
  } else {
    wx <- monthly_weather_cache[[m]]
    if (!is.null(wx)) n_fb_pa <- n_fb_pa + 1L
  }
  if (is.null(wx)) { n_fail_pa <- n_fail_pa + 1L; next }
  
  slope_deg     <- as.numeric(topo_batch_pa[i, "slope_deg"])
  aspect_deg    <- as.numeric(topo_batch_pa[i, "aspect_deg"])
  ruminant_dens <- as.numeric(rd_batch_pa[i,   "ruminant_density"])
  
  if (any(is.na(c(slope_deg, aspect_deg)))) {
    n_fail_pa <- n_fail_pa + 1L; next }
  if (is.na(ruminant_dens)) ruminant_dens <- 0
  
  wx_ex <- tryCatch(terra::extract(wx, cm), error = function(e) NULL)
  if (is.null(wx_ex) || nrow(wx_ex) == 0L) {
    n_fail_pa <- n_fail_pa + 1L; next }
  
  .wv <- function(col) if (col %in% names(wx_ex))
    as.numeric(wx_ex[1L, col]) else NA_real_
  
  tmin_c    <- .wv("tmin_c")
  tmean_c   <- .wv("tmean_c")
  precip_mm <- .wv("precip_mm")
  NDVI_raw  <- .wv("NDVI")
  MNDWI_raw <- .wv("MNDWI")
  
  # ── Single-layer raster extractor (used by lag extraction) ──────────────────
  .ex1 <- function(r) {
    ex <- tryCatch(terra::extract(r, cm), error = function(e) NULL)
    if (is.null(ex) || nrow(ex) == 0L) return(NA_real_)
    lname <- names(ex)[names(ex) != "ID"][1L]
    as.numeric(ex[1L, lname])
  }
  
  # ── Lags (precip, MNDWI, NDVI, tmin_c × lag1-3) ──────────────────────────────
  lag_vals <- list(); lag_ok <- TRUE
  for (lv in LAG_VARS) {
    for (ls in 1:3) {
      lag_r <- .get_lag_raster(yr_chr, m, ls, lv)
      if (is.null(lag_r)) { lag_ok <- FALSE; break }
      lag_vals[[paste0(tolower(lv), "_lag", ls)]] <- .ex1(lag_r)
    }
    if (!lag_ok) break
  }
  if (!lag_ok || any(is.na(unlist(lag_vals)))) {
    n_fail_pa <- n_fail_pa + 1L; next }
  
  lc_r <- annual_lc_cache[[yr_chr]]
  if (is.null(lc_r)) { n_fail_pa <- n_fail_pa + 1L; next }
  
  lc_ex <- tryCatch(terra::extract(lc_r, cm), error = function(e) NULL)
  if (is.null(lc_ex) || nrow(lc_ex) == 0L) {
    n_fail_pa <- n_fail_pa + 1L; next }
  
  lc_vals <- tryCatch(
    as.numeric(lc_ex[1L, RVF_CLASS_NAMES]),
    error = function(e) rep(NA_real_, length(RVF_CLASS_NAMES)))
  if (any(is.na(lc_vals))) { n_fail_pa <- n_fail_pa + 1L; next }
  
  lc_list        <- as.list(lc_vals)
  names(lc_list) <- RVF_CLASS_NAMES
  
  row_df <- data.frame(
    pseudo_id        = pt$pseudo_id,
    occurrence_id    = pt$occurrence_id,
    lon              = pt$lon,
    lat              = pt$lat,
    year             = as.integer(pt$year),
    month_num        = as.integer(m),
    slope_deg        = slope_deg,
    aspect_deg       = aspect_deg,
    tmin_c           = tmin_c,         # lag 0
    tmean_c          = tmean_c,        # lag 0
    precip_mm        = precip_mm,      # lag 0
    NDVI             = NDVI_raw,       # lag 0
    MNDWI            = MNDWI_raw,      # lag 0
    precip_lag1      = lag_vals[["precip_lag1"]],
    precip_lag2      = lag_vals[["precip_lag2"]],
    precip_lag3      = lag_vals[["precip_lag3"]],
    ndvi_lag1        = lag_vals[["ndvi_lag1"]],
    ndvi_lag2        = lag_vals[["ndvi_lag2"]],
    ndvi_lag3        = lag_vals[["ndvi_lag3"]],
    mndwi_lag1       = lag_vals[["mndwi_lag1"]],
    mndwi_lag2       = lag_vals[["mndwi_lag2"]],
    mndwi_lag3       = lag_vals[["mndwi_lag3"]],
    tmin_c_lag1      = lag_vals[["tmin_c_lag1"]],
    tmin_c_lag2      = lag_vals[["tmin_c_lag2"]],
    tmin_c_lag3      = lag_vals[["tmin_c_lag3"]],
    ruminant_density = ruminant_dens,
    pa               = 0L,
    stringsAsFactors = FALSE
  )
  
  row_df <- cbind(row_df, as.data.frame(lc_list, stringsAsFactors = FALSE))
  extracted_pa[[length(extracted_pa) + 1L]] <- row_df
  n_ok_pa <- n_ok_pa + 1L
}

cat(sprintf("\nPA extraction complete:\n"))
cat(sprintf("  Successful        : %d\n", n_ok_pa))
cat(sprintf("  Failed / skipped  : %d\n", n_fail_pa))
cat(sprintf("  Year-specific wx  : %d\n", n_ys_pa))
cat(sprintf("  Climatological fb : %d\n\n", n_fb_pa))

if (n_ok_pa == 0L)
  stop("No pseudo-absences extracted. Check caches.")

pseudo_data_all <- dplyr::bind_rows(extracted_pa)

# ── Verify occurrence_id coverage ────────────────────────────────────────────
n_occ_covered <- length(unique(pseudo_data_all$occurrence_id))
cat(sprintf("Occurrences with at least 1 extracted PA : %d / %d\n",
            n_occ_covered, n_pres))

pa_per_occ <- table(pseudo_data_all$occurrence_id)
cat(sprintf("PAs per occurrence after extraction      : min=%d  max=%d  mean=%.1f\n\n",
            min(pa_per_occ), max(pa_per_occ), mean(pa_per_occ)))

# ── Add occurrence_id to sdm_points_df for downstream linkage ────────────────
# Each occurrence gets an occurrence_id = its row index in sdm_points_df
sdm_points_df$occurrence_id <- seq_len(nrow(sdm_points_df))
assign("sdm_points_df", sdm_points_df, envir = .GlobalEnv)

# ── Save ──────────────────────────────────────────────────────────────────────
write.csv(pseudo_data_all,
          file.path(output_dir, "pseudoabsence_data_with_variables.csv"),
          row.names = FALSE)
saveRDS(pseudo_data_all,
        file.path(output_dir, "pseudoabsence_data_with_variables.rds"))

.log("Section 1.7 complete")

cat("===================================================\n")
cat("SECTION 1.7 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("pseudo_data_all : %d rows x %d columns\n",
            nrow(pseudo_data_all), ncol(pseudo_data_all)))
cat(sprintf("Presence : PA   : %d : %d (ratio 1:%.2f)\n",
            nrow(sdm_points_df),
            nrow(pseudo_data_all),
            nrow(pseudo_data_all) / nrow(sdm_points_df)))
cat(sprintf("occurrence_id range: %d to %d\n",
            min(pseudo_data_all$occurrence_id),
            max(pseudo_data_all$occurrence_id)))
cat("\nProceed to section_1_8_9_10.R\n\n")





############################################
# SECTION 1.8 — DATA COMBINATION & SPATIAL CV
#
# REQUIRES: 1.5, 1.7
# PRODUCES: combined_complete (with fold column)
############################################

cat("===================================================\n")
cat("SECTION 1.8 — DATA COMBINATION & SPATIAL CV\n")
cat("===================================================\n\n")

required_objects <- c("sdm_points_df", "pseudo_data_all",
                      "topography", "N_CV_FOLDS",
                      "CV_BLOCK_SIZE_M", "output_dir", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

# ── Shared columns only ───────────────────────────────────────────────────────
common_cols <- intersect(names(sdm_points_df), names(pseudo_data_all))

lc_pres <- grep("^lc_", names(sdm_points_df),   value = TRUE)
lc_abs  <- grep("^lc_", names(pseudo_data_all),  value = TRUE)
lc_miss <- setdiff(lc_pres, lc_abs)
if (length(lc_miss) > 0L)
  warning("LC columns in presences but not PAs: ",
          paste(lc_miss, collapse = ", "))

combined_data <- rbind(
  sdm_points_df[, common_cols],
  pseudo_data_all[, common_cols]
)

cat(sprintf("Combined: %d presence + %d absence = %d total\n\n",
            sum(combined_data$pa == 1L),
            sum(combined_data$pa == 0L),
            nrow(combined_data)))

# ── Spatial CV ────────────────────────────────────────────────────────────────
combined_sf <- sf::st_as_sf(combined_data,
                            coords = c("lon","lat"), crs = 4326L)

tryCatch({
  cv <- blockCV::cv_spatial(
    x         = combined_sf,
    column    = "pa",
    r         = topography[[1L]],
    size      = CV_BLOCK_SIZE_M,
    k         = N_CV_FOLDS,
    hexagon   = FALSE,
    selection = "random",
    progress  = FALSE,
    plot      = FALSE
  )
  combined_sf$fold <- if ("folds_ids" %in% names(cv)) cv$folds_ids
  else cv$folds
  cat("Spatial CV folds assigned successfully.\n")
  
}, error = function(e) {
  warning("cv_spatial FAILED — using random folds: ", e$message)
  combined_sf$fold <<- sample(rep(1:N_CV_FOLDS,
                                  length.out = nrow(combined_sf)))
})

coords_all         <- sf::st_coordinates(combined_sf)
combined_data$lon  <- coords_all[, 1L]
combined_data$lat  <- coords_all[, 2L]
combined_data$fold <- as.integer(combined_sf$fold)

combined_complete  <- combined_data[!is.na(combined_data$fold), ]

cat(sprintf("Final dataset: %d rows, %d folds\n\n",
            nrow(combined_complete), N_CV_FOLDS))

for (f in seq_len(N_CV_FOLDS)) {
  fd <- combined_complete[combined_complete$fold == f, ]
  cat(sprintf("  Fold %d: %d presence, %d absence\n",
              f, sum(fd$pa == 1L), sum(fd$pa == 0L)))
}
cat("\n")

write.csv(combined_complete,
          file.path(output_dir, "combined_data_with_folds.csv"),
          row.names = FALSE)
saveRDS(combined_complete,
        file.path(output_dir, "combined_data_with_folds.rds"))

.log("Section 1.8 complete")

cat("===================================================\n")
cat("SECTION 1.8 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("combined_complete: %d rows x %d cols\n",
            nrow(combined_complete), ncol(combined_complete)))
cat("\nProceed to section_1_9\n\n")


############################################
# SECTION 1.9 — DATA CLEANING
#
# REQUIRES: 1.8, candidate_variables
# PRODUCES: combined_complete (cleaned)
############################################

cat("===================================================\n")
cat("SECTION 1.9 — DATA CLEANING\n")
cat("===================================================\n\n")

required_objects <- c("combined_complete", "candidate_variables",
                      "dir_diagnostics", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

pred_cols_present <- intersect(candidate_variables,
                               names(combined_complete))
n_before          <- nrow(combined_complete)

# ── NA report ─────────────────────────────────────────────────────────────────
na_counts <- colSums(is.na(
  combined_complete[, pred_cols_present, drop = FALSE]))
na_cols   <- na_counts[na_counts > 0L]

if (length(na_cols) > 0L) {
  cat("Columns with NA values:\n")
  for (cn in names(na_cols))
    cat(sprintf("  %-40s : %d NAs\n", cn, na_cols[cn]))
  cat("\n")
} else {
  cat("No NA values in any candidate variable column.\n\n")
}

# ── Remove rows with any NA ───────────────────────────────────────────────────
complete_rows     <- complete.cases(
  combined_complete[, pred_cols_present, drop = FALSE])
combined_complete <- combined_complete[complete_rows, ]
n_removed_na      <- n_before - nrow(combined_complete)

cat(sprintf("Rows removed (NA)  : %d\n", n_removed_na))
cat(sprintf("Rows remaining     : %d\n\n", nrow(combined_complete)))

# ── IQR outlier flagging (report only) ───────────────────────────────────────
cat("IQR outlier flags (3 x IQR, report only):\n")
outlier_report <- data.frame(variable   = character(),
                             n_outliers = integer(),
                             pct        = numeric(),
                             stringsAsFactors = FALSE)

for (col in pred_cols_present) {
  x    <- combined_complete[[col]]
  q1   <- quantile(x, 0.25, na.rm = TRUE)
  q3   <- quantile(x, 0.75, na.rm = TRUE)
  iqr  <- q3 - q1
  n_out <- sum(x < (q1 - 3*iqr) | x > (q3 + 3*iqr), na.rm = TRUE)
  if (n_out > 0L) {
    pct <- round(100 * n_out / length(x), 2)
    cat(sprintf("  %-40s : %d (%.2f%%)\n", col, n_out, pct))
    outlier_report <- rbind(outlier_report,
                            data.frame(variable   = col,
                                       n_outliers = n_out,
                                       pct        = pct,
                                       stringsAsFactors = FALSE))
  }
}
if (nrow(outlier_report) == 0L) cat("  None flagged.\n")
cat("\n")

# ── Value range validation ────────────────────────────────────────────────────
cat("LC value range validation:\n")
lc_cols <- grep("^lc_", pred_cols_present, value = TRUE)
for (col in lc_cols) {
  rng    <- range(combined_complete[[col]], na.rm = TRUE)
  status <- if (rng[1L] >= 0 && rng[2L] <= 1) "OK" else "OUT OF [0,1]"
  cat(sprintf("  %-40s : [%.4f, %.4f] %s\n",
              col, rng[1L], rng[2L], status))
}
cat("\n")

# ── Save ──────────────────────────────────────────────────────────────────────
write.csv(combined_complete,
          file.path(output_dir, "combined_data_with_folds.csv"),
          row.names = FALSE)
saveRDS(combined_complete,
        file.path(output_dir, "combined_data_with_folds.rds"))

if (nrow(outlier_report) > 0L)
  write.csv(outlier_report,
            file.path(dir_diagnostics, "outlier_flags.csv"),
            row.names = FALSE)

write.csv(
  data.frame(
    metric = c("rows_before_cleaning","rows_removed_na",
               "rows_after_cleaning","presence_count","absence_count"),
    value  = c(n_before, n_removed_na, nrow(combined_complete),
               sum(combined_complete$pa == 1L),
               sum(combined_complete$pa == 0L))
  ),
  file.path(dir_diagnostics, "data_quality_report.csv"),
  row.names = FALSE
)

.log("Section 1.9 complete")

cat("===================================================\n")
cat("SECTION 1.9 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("combined_complete: %d rows (presence=%d, absence=%d)\n",
            nrow(combined_complete),
            sum(combined_complete$pa == 1L),
            sum(combined_complete$pa == 0L)))
cat("\nProceed to section_1.9b\n\n")








############################################
# SECTION 1.10 — MONTHLY OCCURRENCE PLOT
#
# NOTE: Uses sdm_points_df — NOT presence_data.
# presence_data has month_num removed after
# section 1.5. sdm_points_df retains all
# extracted columns including month_num.
#
# REQUIRES: 1.5 (sdm_points_df), 0 (WET_MONTHS)
# PRODUCES: monthly_occurrence_barplot.png
#           monthly_occurrence_summary.csv
############################################

cat("===================================================\n")
cat("SECTION 1.10 — MONTHLY OCCURRENCE ANALYSIS\n")
cat("===================================================\n\n")

required_objects <- c("sdm_points_df", "WET_MONTHS",
                      "dir_figures", "dir_tables", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

# Confirm month_num exists and is populated
if (!"month_num" %in% names(sdm_points_df))
  stop("month_num column not found in sdm_points_df. Check section 1.5.")

if (all(is.na(sdm_points_df$month_num)))
  stop("month_num is entirely NA in sdm_points_df. Check section 1.5.")

cat(sprintf("Using sdm_points_df: %d records\n\n", nrow(sdm_points_df)))

# ── Aggregate by calendar month ───────────────────────────────────────────────
month_counts <- as.data.frame(
  table(factor(sdm_points_df$month_num,
               levels = 1:12,
               labels = month.name)),
  stringsAsFactors = FALSE
)
names(month_counts)      <- c("month_name", "count")
month_counts$month_num   <- 1:12
month_counts$season      <- ifelse(month_counts$month_num %in% WET_MONTHS,
                                   "Wet", "Dry")

# ── Summary statistics ─────────────────────────────────────────────────────────
peak_month <- month_counts$month_name[which.max(month_counts$count)]
low_month  <- month_counts$month_name[which.min(month_counts$count)]
wet_total  <- sum(month_counts$count[month_counts$season == "Wet"])
dry_total  <- sum(month_counts$count[month_counts$season == "Dry"])

cat(sprintf("Peak month      : %s (%d occurrences)\n",
            peak_month, max(month_counts$count)))
cat(sprintf("Lowest month    : %s (%d occurrences)\n",
            low_month, min(month_counts$count)))
cat(sprintf("Wet season total: %d\n", wet_total))
cat(sprintf("Dry season total: %d\n", dry_total))
cat(sprintf("Wet : Dry ratio : %.2f\n\n",
            wet_total / max(dry_total, 1L)))

# ── Monthly distribution table ────────────────────────────────────────────────
cat("Monthly distribution:\n")
for (i in seq_len(nrow(month_counts))) {
  cat(sprintf("  %-12s : %d\n",
              month_counts$month_name[i],
              month_counts$count[i]))
}
cat("\n")

# ── Plot ──────────────────────────────────────────────────────────────────────
month_counts$month_name <- factor(month_counts$month_name,
                                  levels = month.name)

p_monthly <- ggplot2::ggplot(
  month_counts,
  ggplot2::aes(x = month_name, y = count, fill = season)) +
  ggplot2::geom_col(width = 0.7, colour = "white") +
  ggplot2::geom_text(
    ggplot2::aes(label = count),
    vjust = -0.4, size = 3.5, fontface = "bold") +
  ggplot2::scale_fill_manual(
    values = c("Wet" = "#2196F3", "Dry" = "#FF9800"),
    name   = "Season"
  ) +
  ggplot2::scale_y_continuous(
    expand = ggplot2::expansion(mult = c(0, 0.15))) +
  ggplot2::labs(
    title    = "RVF Occurrence Records by Calendar Month",
    subtitle = sprintf(
      "All years pooled | n = %d records | Peak: %s | Wet total: %d | Dry total: %d",
      nrow(sdm_points_df), peak_month, wet_total, dry_total),
    x        = "Month",
    y        = "Number of Occurrences"
  ) +
  ggplot2::theme_minimal(base_size = 12) +
  ggplot2::theme(
    plot.title         = ggplot2::element_text(face = "bold", size = 14),
    plot.subtitle      = ggplot2::element_text(size = 10, colour = "grey40"),
    axis.text.x        = ggplot2::element_text(angle = 45, hjust = 1),
    legend.position    = "top",
    panel.grid.major.x = ggplot2::element_blank()
  )

plot_file <- file.path(dir_figures, "monthly_occurrence_barplot.png")
ggplot2::ggsave(plot_file, p_monthly, width = 10, height = 6, dpi = 300)
cat(sprintf("Plot saved:\n  %s\n\n", plot_file))

# ── Save CSV ──────────────────────────────────────────────────────────────────
write.csv(month_counts,
          file.path(dir_tables, "monthly_occurrence_summary.csv"),
          row.names = FALSE)

.log("Section 1.10 complete")

cat("===================================================\n")
cat("SECTION 1.10 COMPLETE\n")
cat("===================================================\n\n")
cat("Proceed to section_1_11\n\n")





############################################
# SECTION 1.11 — LC COHEN'S D SCREENING
#
# PURPOSE:
#   Computes Cohen's d for all LC variables
#   comparing presence vs absence locations.
#   Variables below |d| < COHENS_D_THRESHOLD
#   are dropped from LC_VARS_RETAINED.
#
#   If ALL d values are near-zero (< 0.05),
#   a diagnostic is printed to flag a likely
#   upstream extraction issue rather than
#   silently proceeding with no LC variables.
#
#   Climate and topographic variables skip
#   this step — they enter VIF directly.
#
# REQUIRES: 1.8, 1.9
# PRODUCES:
#   LC_VARS_RETAINED
#   LC_VARS_DROPPED
#   candidate_variables_clean
#   lc_cohens_d.csv
#   lc_cohens_d_plot.png
############################################

cat("===================================================\n")
cat("SECTION 1.11 — LC COHEN'S D SCREENING\n")
cat("===================================================\n\n")

required_objects <- c("combined_complete", "RVF_CLASS_NAMES",
                      "candidate_variables",
                      "dir_diagnostics", "dir_figures", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

COHENS_D_THRESHOLD <- 0.20

lc_cols_present <- intersect(RVF_CLASS_NAMES, names(combined_complete))
if (length(lc_cols_present) == 0L)
  stop("No LC columns found in combined_complete.")

pres <- combined_complete[combined_complete$pa == 1L, ]
abs  <- combined_complete[combined_complete$pa == 0L, ]

cat(sprintf("Presence records   : %d\n", nrow(pres)))
cat(sprintf("Absence records    : %d\n", nrow(abs)))
cat(sprintf("LC variables       : %d\n", length(lc_cols_present)))
cat(sprintf("Threshold          : |d| >= %.2f\n\n", COHENS_D_THRESHOLD))


# ── Upstream extraction diagnostic ───────────────────────────────────────────
# Check whether LC values are genuinely varying before computing d.
# If all LC columns are zero or constant the extraction failed upstream.
lc_means_pres <- colMeans(pres[, lc_cols_present, drop = FALSE],
                          na.rm = TRUE)
lc_means_abs  <- colMeans(abs[, lc_cols_present, drop = FALSE],
                          na.rm = TRUE)
lc_vars_all   <- apply(combined_complete[, lc_cols_present, drop = FALSE],
                       2L, var, na.rm = TRUE)

cat("LC extraction diagnostic (mean values):\n")
cat(sprintf("  %-40s  %8s  %8s  %8s\n",
            "Variable", "Pres mean", "Abs mean", "Variance"))

cat(strrep("-", 72), "\n")

for (col in lc_cols_present) {
  cat(sprintf("  %-40s  %8.4f  %8.4f  %8.6f\n",
              col, lc_means_pres[col],
              lc_means_abs[col],
              lc_vars_all[col]))
}
cat("\n")

# Warn if all means are near zero — suggests extraction produced zeros
all_near_zero <- all(lc_means_pres < 0.001 & lc_means_abs < 0.001)
if (all_near_zero) {
  cat(paste0(
    "WARNING: All LC variable means are near zero for both\n",
    "presence and absence points. This strongly suggests\n",
    "the LC extraction in sections 1.5 or 1.7 failed silently\n",
    "and produced zero values instead of real proportions.\n\n",
    "Recommended action:\n",
    "  1. Check annual_lc_cache is populated correctly\n",
    "  2. Check RVF_CLASS_NAMES matches column names in lc_cache\n",
    "  3. Rerun sections 1.5, 1.7, 1.8, 1.9 before retrying 1.11\n\n",
    "Cohen's d will still be computed but results will be\n",
    "uninformative until the extraction issue is resolved.\n\n"
  ))
}


# ── Compute Cohen's d ─────────────────────────────────────────────────────────
results <- data.frame(
  variable  = character(),
  mean_pres = numeric(),
  mean_abs  = numeric(),
  sd_pres   = numeric(),
  sd_abs    = numeric(),
  pooled_sd = numeric(),
  cohens_d  = numeric(),
  abs_d     = numeric(),
  retained  = logical(),
  stringsAsFactors = FALSE
)

for (lc_var in lc_cols_present) {
  
  x_pres <- pres[[lc_var]]
  x_abs  <- abs[[lc_var]]
  
  m_pres <- mean(x_pres, na.rm = TRUE)
  m_abs  <- mean(x_abs,  na.rm = TRUE)
  s_pres <- sd(x_pres,   na.rm = TRUE)
  s_abs  <- sd(x_abs,    na.rm = TRUE)
  n_pres <- sum(!is.na(x_pres))
  n_abs  <- sum(!is.na(x_abs))
  
  pooled_sd <- sqrt(((n_pres - 1L) * s_pres^2 +
                       (n_abs  - 1L) * s_abs^2) /
                      (n_pres + n_abs - 2L))
  
  d <- if (is.na(pooled_sd) || pooled_sd == 0) 0
  else (m_pres - m_abs) / pooled_sd
  
  results <- rbind(results, data.frame(
    variable  = lc_var,
    mean_pres = round(m_pres,    4),
    mean_abs  = round(m_abs,     4),
    sd_pres   = round(s_pres,    4),
    sd_abs    = round(s_abs,     4),
    pooled_sd = round(pooled_sd, 4),
    cohens_d  = round(d,         4),
    abs_d     = round(abs(d),    4),
    retained  = abs(d) >= COHENS_D_THRESHOLD,
    stringsAsFactors = FALSE
  ))
}

results <- results[order(-results$abs_d), ]


# ── Print results ─────────────────────────────────────────────────────────────
cat("Cohen's d results (sorted by |d|):\n\n")
cat(sprintf("  %-40s  %7s  %7s  %-16s  %s\n",
            "Variable", "d", "|d|", "Direction", "Decision"))
cat(strrep("-", 80), "\n")

for (i in seq_len(nrow(results))) {
  r   <- results[i, ]
  dir <- if (r$cohens_d >  0.001) "higher in pres"
  else if (r$cohens_d < -0.001) "higher in abs"
  else "no difference"
  cat(sprintf("  %-40s  %+7.4f  %7.4f  %-16s  %s\n",
              r$variable, r$cohens_d, r$abs_d, dir,
              if (r$retained) "RETAIN" else "DROP"))
}
cat("\n")


# ── Summary ───────────────────────────────────────────────────────────────────
LC_VARS_RETAINED <- results$variable[results$retained]
LC_VARS_DROPPED  <- results$variable[!results$retained]

cat(sprintf("Retained : %d\n", length(LC_VARS_RETAINED)))
for (v in LC_VARS_RETAINED) cat(sprintf("  %s\n", v))
cat(sprintf("\nDropped  : %d\n", length(LC_VARS_DROPPED)))
for (v in LC_VARS_DROPPED)  cat(sprintf("  %s\n", v))
cat("\n")

# If all dropped, warn and keep all to prevent empty LC set
if (length(LC_VARS_RETAINED) == 0L) {
  cat(paste0(
    "WARNING: All LC variables dropped by Cohen's d threshold.\n",
    "This is likely caused by an upstream extraction issue\n",
    "producing near-zero LC values for all points.\n\n",
    "FALLBACK: Retaining all LC variables for now.\n",
    "Fix the extraction issue and rerun section 1.11.\n\n"
  ))
  LC_VARS_RETAINED <- lc_cols_present
  LC_VARS_DROPPED  <- character(0)
}


# ── Build candidate_variables_clean ──────────────────────────────────────────
non_lc_candidates         <- candidate_variables[
  !grepl("^lc_", candidate_variables)]
candidate_variables_clean <- c(non_lc_candidates, LC_VARS_RETAINED)

cat(sprintf("candidate_variables_clean: %d variables\n",
            length(candidate_variables_clean)))
cat(sprintf("  Non-LC  : %d\n", length(non_lc_candidates)))
cat(sprintf("  LC kept : %d\n\n", length(LC_VARS_RETAINED)))


# ── Save CSV ──────────────────────────────────────────────────────────────────
write.csv(results,
          file.path(dir_diagnostics, "lc_cohens_d.csv"),
          row.names = FALSE)


# ── Plot ──────────────────────────────────────────────────────────────────────
tryCatch({
  
  pd          <- results
  pd$variable <- factor(pd$variable,
                        levels = pd$variable[order(pd$cohens_d)])
  pd$status   <- ifelse(pd$retained, "Retained", "Dropped")
  
  p_d <- ggplot2::ggplot(pd,
                         ggplot2::aes(x = cohens_d, y = variable, fill = status)) +
    ggplot2::geom_col(width = 0.7) +
    ggplot2::geom_vline(xintercept =  COHENS_D_THRESHOLD,
                        linetype = "dashed", colour = "#E74C3C",
                        linewidth = 0.8) +
    ggplot2::geom_vline(xintercept = -COHENS_D_THRESHOLD,
                        linetype = "dashed", colour = "#E74C3C",
                        linewidth = 0.8) +
    ggplot2::geom_vline(xintercept = 0, colour = "black",
                        linewidth = 0.4) +
    ggplot2::geom_text(
      ggplot2::aes(label = sprintf("%.3f", cohens_d)),
      hjust = ifelse(pd$cohens_d >= 0, -0.15, 1.15),
      size  = 3.2) +
    ggplot2::scale_fill_manual(
      values = c("Retained" = "#2ECC71", "Dropped" = "#E74C3C"),
      name   = NULL
    ) +
    ggplot2::scale_x_continuous(
      limits = c(min(pd$cohens_d) - 0.15, max(pd$cohens_d) + 0.15)
    ) +
    ggplot2::labs(
      title    = "Cohen's d — LC Variables: Presence vs Absence",
      subtitle = sprintf(
        "Threshold |d| >= %.2f  |  Retained: %d  |  Dropped: %d",
        COHENS_D_THRESHOLD,
        length(LC_VARS_RETAINED),
        length(LC_VARS_DROPPED)),
      x        = "Cohen's d  (positive = higher in presence)",
      y        = NULL
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      plot.title         = ggplot2::element_text(face = "bold"),
      legend.position    = "bottom",
      panel.grid.major.y = ggplot2::element_blank()
    )
  
  ggplot2::ggsave(
    file.path(dir_diagnostics, "lc_cohens_d_plot.png"),
    p_d, width = 10, height = 7, dpi = 300
  )
  cat("Cohen's d plot saved.\n\n")
  
}, error = function(e) cat(sprintf("Plot failed: %s\n\n", e$message)))

.log(sprintf("Section 1.11 complete — retained: %d, dropped: %d",
             length(LC_VARS_RETAINED), length(LC_VARS_DROPPED)))

cat("===================================================\n")
cat("SECTION 1.11 COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("LC_VARS_RETAINED         : %d\n", length(LC_VARS_RETAINED)))
cat(sprintf("LC_VARS_DROPPED          : %d\n", length(LC_VARS_DROPPED)))
cat(sprintf("candidate_variables_clean: %d variables\n",
            length(candidate_variables_clean)))
cat("\nProceed to section_2_0_data_preparation.R\n\n")




############################################
# SECTION 2.0 — DATA PREPARATION
#
# Combines:
#   - All non-LC candidate variables
#     (weather, topography, livestock, lags)
#   - Only LC variables retained by
#     Cohen's d in section 1.11
#
# Dropped LC variables never enter
# correlation, VIF, or modelling.
#

#   - Fixed the trailing-comma syntax error in wx_vars
#     and added the lag variables to the breakdown.
#   - manual_feature_selection now uses the direct lag
#     columns instead of the retired *_lwi indices.
#
# REQUIRES: 1.9, 1.11, 0
# PRODUCES:
#   pred_cols_avail  — clean variable list
#   X_candidates     — full candidate matrix
#   y, y_numeric, folds
#   cv_folds
#   train_temporal, test_temporal
############################################

cat("===================================================\n")
cat("SECTION 2.0 — DATA PREPARATION\n")
cat("===================================================\n\n")

required_objects <- c("combined_complete", "candidate_variables",
                      "LC_VARS_RETAINED", "LC_VARS_DROPPED",
                      "TRAIN_END_DATE", "N_CV_FOLDS",
                      "GLOBAL_SEED", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", "),
             "\nRun sections 0, 0.1, 0.2, 1.8, 1.9, 1.11 first."))

set.seed(GLOBAL_SEED)


# ── Build variable set ────────────────────────────────────────────────────────
# Non-LC variables: weather, topography, livestock, lags
# These are not screened by Cohen's d — they all proceed
non_lc_vars <- candidate_variables[!grepl("^lc_", candidate_variables)]

# Combined set: non-LC + only retained LC variables
vars_for_modelling <- c(non_lc_vars, LC_VARS_RETAINED)

# Keep only those that actually exist in combined_complete
pred_cols_avail <- intersect(vars_for_modelling, names(combined_complete))

# Report any missing
missing_vars <- setdiff(vars_for_modelling, names(combined_complete))
if (length(missing_vars) > 0L)
  warning("Variables not found in combined_complete: ",
          paste(missing_vars, collapse = ", "))

cat("pred_cols_avail:", length(pred_cols_avail), "columns\n")
cat("Lag columns found:",
    paste(grep("_lag[0-9]$", pred_cols_avail, value = TRUE),
          collapse = ", "), "\n\n")


# ── Print variable breakdown by domain ───────────────────────────────────────
topo_vars <- intersect(c("slope_deg","aspect_deg","elevation_m"),
                       pred_cols_avail)
wx_vars   <- intersect(c(
  # Raw climate (current month, lag 0)
  "tmin_c", "tmean_c", "precip_mm", "NDVI", "MNDWI",
  # Precipitation lags
  "precip_lag1", "precip_lag2", "precip_lag3",
  # NDVI lags
  "ndvi_lag1", "ndvi_lag2", "ndvi_lag3",
  # MNDWI lags
  "mndwi_lag1", "mndwi_lag2", "mndwi_lag3",
  # Minimum temperature lags
  "tmin_c_lag1", "tmin_c_lag2", "tmin_c_lag3"
), pred_cols_avail)
ls_vars   <- intersect("ruminant_density", pred_cols_avail)
lc_vars   <- intersect(LC_VARS_RETAINED,   pred_cols_avail)

cat("Variables entering diagnostics and modelling:\n\n")

cat(sprintf("  Topographic (%d):\n", length(topo_vars)))
for (v in topo_vars) cat(sprintf("    %s\n", v))

cat(sprintf("\n  Weather / Climate + Lags (%d):\n", length(wx_vars)))
for (v in wx_vars) cat(sprintf("    %s\n", v))

cat(sprintf("\n  Livestock (%d):\n", length(ls_vars)))
for (v in ls_vars) cat(sprintf("    %s\n", v))

cat(sprintf("\n  Land Cover — retained by Cohen's d (%d):\n",
            length(lc_vars)))
for (v in lc_vars) cat(sprintf("    %s\n", v))

if (length(LC_VARS_DROPPED) > 0L) {
  cat(sprintf("\n  Land Cover — DROPPED by Cohen's d (%d):\n",
              length(LC_VARS_DROPPED)))
  for (v in LC_VARS_DROPPED) cat(sprintf("    %s\n", v))
}

cat(sprintf("\nTotal variables available for diagnostics: %d\n\n",
            length(pred_cols_avail)))


# ── MANUAL FEATURE SELECTION FOR VIF AND CORRELATION ─────────────────────────
# Edit this vector to control exactly which variables enter
# section 2.1 correlation and VIF analysis.
# Set to NULL to use ALL pred_cols_avail (recommended for a
# first run so the diagnostics see every candidate).
#
# Direct-lag version: the four dynamic drivers each contribute
# lag1-3 columns, replacing the retired DLNM lag-weighted indices.
# After reviewing VIF / correlation in section 2.1 you may trim
# collinear lags here (lag1/2/3 of the same variable often
# correlate) and rerun from 2.1b.

manual_feature_selection <- c(
  "slope_deg",
  "lc_woody_savanna",
  "lc_grassland",
  "lc_savanna",
  "lc_cropland_natural_mosaic",
  "lc_evergreen_broadleaf_forest",
  "lc_urban",
  "lc_cropland",
  "lc_permanent_wetland",
  # Direct lags (replacing the retired DLNM lag-weighted indices)
  "precip_lag1", "precip_lag2", "precip_lag3",
  "ndvi_lag1",   "ndvi_lag2",   "ndvi_lag3",
  "mndwi_lag1",  "mndwi_lag2",  "mndwi_lag3",
  "tmin_c_lag1", "tmin_c_lag2", "tmin_c_lag3"
)


if (!is.null(manual_feature_selection)) {
  not_found <- setdiff(manual_feature_selection, pred_cols_avail)
  if (length(not_found) > 0L)
    warning("Manual selection: variables not available: ",
            paste(not_found, collapse = ", "))
  pred_cols_avail <- intersect(manual_feature_selection, pred_cols_avail)
  cat(sprintf("MANUAL SELECTION ACTIVE: %d variables\n", length(pred_cols_avail)))
  cat(paste0("  ", pred_cols_avail, collapse = "\n"), "\n\n")
} else {
  cat("Manual selection: OFF — all available variables used.\n\n")
}


# ── Build candidate matrix ────────────────────────────────────────────────────
X_candidates           <- as.matrix(
  combined_complete[, pred_cols_avail, drop = FALSE])
storage.mode(X_candidates) <- "numeric"

y         <- as.factor(combined_complete$pa)
y_numeric <- as.numeric(as.character(y))
folds     <- as.integer(combined_complete$fold)

stopifnot("y must be binary 0/1" = all(y_numeric %in% c(0, 1)))

cat(sprintf("Total rows    : %d\n", nrow(X_candidates)))
cat(sprintf("Presence (1)  : %d\n", sum(y_numeric == 1L)))
cat(sprintf("Absence  (0)  : %d\n", sum(y_numeric == 0L)))
cat(sprintf("Predictors    : %d\n\n", ncol(X_candidates)))


# ── Build cv_folds ────────────────────────────────────────────────────────────
cv_folds <- lapply(seq_len(N_CV_FOLDS), function(f) which(folds == f))
names(cv_folds) <- paste0("fold_", seq_len(N_CV_FOLDS))

cat("CV fold sizes:\n")
for (f in seq_len(N_CV_FOLDS)) {
  idx <- cv_folds[[f]]
  cat(sprintf("  Fold %d : %d rows  (presence=%d  absence=%d)\n",
              f, length(idx),
              sum(y_numeric[idx] == 1L),
              sum(y_numeric[idx] == 0L)))
}
cat("\n")


# ── Temporal split ────────────────────────────────────────────────────────────
train_end <- as.Date(TRAIN_END_DATE)

combined_complete$date_approx <- as.Date(paste0(
  combined_complete$year, "-",
  sprintf("%02d", combined_complete$month_num), "-01"
))

train_temporal <- which(combined_complete$date_approx <= train_end)
test_temporal  <- which(combined_complete$date_approx >  train_end)

cat(sprintf("Temporal split at %s:\n", TRAIN_END_DATE))
cat(sprintf("  Train : %d rows\n", length(train_temporal)))
cat(sprintf("  Test  : %d rows\n\n", length(test_temporal)))

if (length(train_temporal) < 50L)
  stop("Fewer than 50 training rows — check TRAIN_END_DATE.")
if (length(test_temporal) < 10L)
  warning("Fewer than 10 test rows in temporal split.")

.log("Section 2.0 complete")

cat("===================================================\n")
cat("SECTION 2.0 COMPLETE\n")
cat("===================================================\n\n")
cat("X_candidates ready for section 2.1 diagnostics.\n")
cat("X_matrix will be locked in section 2.1b.\n")
cat("\nProceed to section_2_1_correlation_vif.R\n\n")





############################################
# SECTION 2.1 — CORRELATION & VIF
#
# Runs on the clean variable set from 2.0.
# Zero-variance variables already removed.
# Report only — no dropping here.
# All decisions made in section 2.1b.
#
# REQUIRES: 2.0
# PRODUCES:
#   correlation_matrix.csv
#   vif_results.csv
#   correlation_heatmap.png
#   vif_barplot.png
############################################

cat("===================================================\n")
cat("SECTION 2.1 — CORRELATION & VIF\n")
cat("===================================================\n\n")

required_objects <- c("X_candidates", "pred_cols_avail",
                      "y_numeric", "dir_diagnostics", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

n_vars <- ncol(X_candidates)
cat(sprintf("Variables entering diagnostics: %d\n\n", n_vars))

X_diag <- X_candidates   # already clean from section 1.11
n_diag <- ncol(X_diag)

# ── Domain classification ─────────────────────────────────────────────────────
lc_cols   <- colnames(X_diag)[grepl("^lc_",        colnames(X_diag))]
topo_cols <- colnames(X_diag)[grepl("slope|aspect", colnames(X_diag))]
clim_cols <- setdiff(colnames(X_diag), c(lc_cols, topo_cols))


# ============================================================
# 2.1.1  CORRELATION MATRIX
# ============================================================

cat("Computing correlation matrix...\n")
cor_matrix <- cor(X_diag, use = "complete.obs")

high_cor_pairs <- which(abs(cor_matrix) > 0.7 & cor_matrix != 1,
                        arr.ind = TRUE)

if (nrow(high_cor_pairs) > 0L) {
  
  printed <- character(0)
  cat("\nHigh correlations (|r| > 0.7):\n")
  cat(sprintf("  %-34s  %-34s  %6s  %s\n",
              "Variable 1", "Variable 2", "r", "Note"))
  cat(strrep("-", 85), "\n")
  
  for (i in seq_len(nrow(high_cor_pairs))) {
    v1  <- rownames(cor_matrix)[high_cor_pairs[i, 1L]]
    v2  <- colnames(cor_matrix)[high_cor_pairs[i, 2L]]
    key <- paste(sort(c(v1, v2)), collapse = "||")
    if (key %in% printed) next
    printed <- c(printed, key)
    
    r_val <- cor_matrix[high_cor_pairs[i,1L], high_cor_pairs[i,2L]]
    
    note <- ""
    if ((v1 %in% lc_cols) != (v2 %in% lc_cols))
      note <- "[cross-domain LC vs climate]"
    
    root1 <- gsub("_lag[0-9]|_anomaly", "", v1)
    root2 <- gsub("_lag[0-9]|_anomaly", "", v2)
    if (root1 == root2 && root1 != v1)
      note <- "[same variable family]"
    
    cat(sprintf("  %-34s  %-34s  %+6.3f  %s\n", v1, v2, r_val, note))
  }
  cat("\n")
  
} else {
  cat("No pairs with |r| > 0.7.\n\n")
}

write.csv(as.data.frame(cor_matrix),
          file.path(dir_diagnostics, "correlation_matrix.csv"))


# ============================================================
# 2.1.2  VIF
# ============================================================

cat("Computing VIF...\n\n")

vif_values <- tryCatch({
  
  vif_df  <- as.data.frame(cbind(y = y_numeric, X_diag))
  vif_mod <- lm(y ~ ., data = vif_df)
  raw_vif <- car::vif(vif_mod)
  if (any(!is.finite(raw_vif)))
    stop("Non-finite VIF — using manual fallback.")
  raw_vif
  
}, error = function(e) {
  
  cat(sprintf("Standard VIF failed: %s\nUsing manual VIF...\n\n", e$message))
  
  manual_vif <- setNames(numeric(n_diag), colnames(X_diag))
  for (k in seq_len(n_diag)) {
    r2_k <- tryCatch(
      summary(lm(X_diag[, k] ~ X_diag[, -k]))$r.squared,
      error = function(e2) NA_real_)
    manual_vif[k] <- if (is.na(r2_k) || r2_k >= 1) Inf
    else 1 / (1 - r2_k)
  }
  manual_vif
})

# Print by domain
for (domain_name in c("Climate", "Topographic", "Land Cover")) {
  
  domain_vars <- switch(domain_name,
                        "Climate"     = clim_cols,
                        "Topographic" = topo_cols,
                        "Land Cover"  = lc_cols
  )
  domain_vars <- intersect(domain_vars, names(vif_values))
  if (length(domain_vars) == 0L) next
  
  cat(sprintf("  -- %s --\n", domain_name))
  for (v in domain_vars) {
    vval <- vif_values[v]
    flag <- if (!is.finite(vval))  "  *** Inf"
    else if (vval > 10)    "  *** >10 severe"
    else if (vval > 5)     "  *   5-10 moderate"
    else                   ""
    cat(sprintf("  %-38s : %7.2f%s\n", v, vval, flag))
  }
  cat("\n")
}

cat(sprintf("VIF > 10 : %d  |  VIF 5-10 : %d  |  VIF <=5 : %d\n\n",
            sum(is.finite(vif_values) & vif_values > 10),
            sum(is.finite(vif_values) & vif_values > 5 &
                  vif_values <= 10),
            sum(is.finite(vif_values) & vif_values <= 5)))

vif_df_out <- data.frame(
  variable = names(vif_values),
  vif      = round(as.numeric(vif_values), 3),
  domain   = ifelse(names(vif_values) %in% lc_cols,   "Land Cover",
                    ifelse(names(vif_values) %in% topo_cols,  "Topographic",
                           "Climate")),
  flag     = ifelse(!is.finite(vif_values), "Inf",
                    ifelse(as.numeric(vif_values) > 10,  "severe >10",
                           ifelse(as.numeric(vif_values) > 5,   "moderate 5-10",
                                  "OK"))),
  stringsAsFactors = FALSE
)

write.csv(vif_df_out,
          file.path(dir_diagnostics, "vif_results.csv"),
          row.names = FALSE)


# ============================================================
# 2.1.3  CORRELATION HEATMAP
# ============================================================

tryCatch({
  
  plot_size <- max(10, n_diag * 0.55)
  label_cex <- max(0.4, 0.85 - n_diag * 0.02)
  
  png(file.path(dir_diagnostics, "correlation_heatmap.png"),
      width = plot_size, height = plot_size,
      units = "in", res = 300)
  
  corrplot::corrplot(
    cor_matrix,
    method      = "color",
    type        = "upper",
    order       = "hclust",
    tl.cex      = label_cex,
    tl.col      = "black",
    tl.srt      = 45,
    addCoef.col = if (n_diag <= 14) "black" else NULL,
    number.cex  = max(0.35, 0.65 - n_diag * 0.02),
    title       = sprintf("Correlation Matrix — %d Variables", n_diag),
    mar         = c(0, 0, 2, 0)
  )
  
  dev.off()
  cat("Correlation heatmap saved.\n\n")
  
}, error = function(e) {
  if (dev.cur() > 1L) dev.off()
  cat(sprintf("Heatmap failed: %s\n\n", e$message))
})


# ============================================================
# 2.1.4  VIF BAR CHART
# ============================================================

tryCatch({
  
  vif_plot          <- vif_df_out[is.finite(vif_df_out$vif), ]
  vif_plot$variable <- factor(
    vif_plot$variable,
    levels = vif_plot$variable[order(vif_plot$vif)])
  
  p_vif <- ggplot2::ggplot(vif_plot,
                           ggplot2::aes(x = vif, y = variable, fill = domain)) +
    ggplot2::geom_col(width = 0.7) +
    ggplot2::geom_vline(xintercept = 5,  linetype = "dashed",
                        colour = "#F39C12", linewidth = 0.8) +
    ggplot2::geom_vline(xintercept = 10, linetype = "dashed",
                        colour = "#E74C3C", linewidth = 0.8) +
    ggplot2::scale_fill_manual(
      values = c("Climate"     = "#2E86C1",
                 "Topographic" = "#884EA0",
                 "Land Cover"  = "#28B463"),
      name   = NULL
    ) +
    ggplot2::labs(
      title    = "VIF — All Candidate Variables",
      subtitle = "Orange = 5 (moderate)  |  Red = 10 (severe)  |  Diagnostic only",
      x        = "VIF",
      y        = NULL
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      plot.title         = ggplot2::element_text(face = "bold"),
      panel.grid.major.y = ggplot2::element_blank(),
      legend.position    = "bottom"
    )
  
  ggplot2::ggsave(
    file.path(dir_diagnostics, "vif_barplot.png"),
    p_vif,
    width  = 10,
    height = max(6, n_diag * 0.35),
    dpi    = 300
  )
  cat("VIF bar chart saved.\n\n")
  
}, error = function(e) cat(sprintf("VIF plot failed: %s\n\n", e$message)))

.log("Section 2.1 complete")

cat("===================================================\n")
cat("SECTION 2.1 COMPLETE\n")
cat("===================================================\n\n")
cat("Review before running section 2.1b:\n")
cat(sprintf("  %s/correlation_heatmap.png\n", dir_diagnostics))
cat(sprintf("  %s/vif_barplot.png\n",         dir_diagnostics))
cat(sprintf("  %s/zero_variance_report.csv\n", dir_diagnostics))
cat("\nProceed to section_2_1b_feature_selection.R\n\n")





############################################
# SECTION 2.1b — FEATURE SELECTION
#
# *** THIS IS WHERE YOU SELECT YOUR FEATURES ***
#
# WORKFLOW:
#   1. Review diagnostics/correlation_heatmap.png
#      - Variables with |r| > 0.7 are collinear
#      - Keep the one with stronger ecological
#        justification, drop the other
#
#   2. Review diagnostics/vif_barplot.png
#      - Variables with VIF > 10 should be dropped
#      - Variables with VIF 5-10 consider dropping
#
#   3. Review diagnostics/lc_cohens_d_plot.png
#      - Any LC variables with |d| < 0.20 that
#        survived are weak discriminators
#
#   4. Edit features_to_exclude below
#
#   5. Run this section
#
# Everything downstream uses predictor_cols
# and feature_labels built here.
#
# REQUIRES: 2.1
# PRODUCES:
#   predictor_cols  — locked feature list
#   feature_labels  — human-readable labels
#   X_matrix        — final modelling matrix
############################################

cat("===================================================\n")
cat("SECTION 2.1b — FEATURE SELECTION\n")
cat("===================================================\n\n")

required_objects <- c("X_candidates", "pred_cols_avail",
                      "combined_complete", "y_numeric", "folds",
                      "N_CV_FOLDS", "TRAIN_END_DATE",
                      "dir_feat_select", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]

if (length(missing_obj) > 0L)
  
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

# Load diagnostics to remind you what was flagged
vif_file <- file.path(dir_diagnostics, "vif_results.csv")
cor_file <- file.path(dir_diagnostics, "correlation_matrix.csv")

if (file.exists(vif_file)) {
  vif_tbl <- read.csv(vif_file)
  severe  <- vif_tbl$variable[vif_tbl$flag == "severe >10"]
  moderate <- vif_tbl$variable[vif_tbl$flag == "moderate 5-10"]
  cat("VIF flags from section 2.1:\n")
  if (length(severe)   > 0L) {
    cat(sprintf("  Severe VIF >10   : %s\n",
                paste(severe, collapse=", ")))
  } else {
    cat("  Severe VIF >10   : none\n")
  }
  if (length(moderate) > 0L) {
    cat(sprintf("  Moderate VIF 5-10: %s\n",
                paste(moderate, collapse=", ")))
  } else {
    cat("  Moderate VIF 5-10: none\n")
  }
  cat("\n")
}

cat("High correlations from section 2.1:\n")
cat("  Review diagnostics/correlation_heatmap.png\n\n")


# ============================================================
# *** EDIT HERE — FEATURE SELECTION ***
#
# Add variable names to features_to_exclude based on
# your review of the correlation heatmap and VIF plot.
#
# COMMON REASONS TO EXCLUDE:
#   - VIF > 10 (severe multicollinearity)
#   - |r| > 0.7 with another retained variable
#   - Ecologically redundant (e.g. tmean_c if tmin_c kept)
#   - Near-zero variance after extraction
#
# EXAMPLES (replace with your actual decisions):


#
# SET TO c() TO KEEP ALL AVAILABLE VARIABLES
# ============================================================

features_to_exclude <- c(
  #"tmin_c",        # r = +0.91 with tmean_c. 
  "precip_lag3",   # highly correlated with lag2
  #"precip_lag2",
  #"precip_lag1",
  "aspect_deg",     # VIF > 10
  "ndvi_anomaly",
  "precip_anomaly",
  #"mndwi_lag1",
  "mndwi_lag2",
  "mndwi_lag3",
  "ndvi_lag2",
  "ndvi_lag3",
  "tmin_c_lag2",
  "tmin_c_lag3",
  "lc_closed_shrubland",
  "lc_open_shrubland",
  "lc_woody_savanna",
  "lc_evergreen_broadleaf_forest",
  "lc_water_bodies"
)

# ============================================================
# Force-include any variable regardless of flags.
# Leave empty unless you specifically need to override.
# ============================================================

features_to_force_include <- c("lc_permanent_wetland"
                               
)

# ============================================================
# END OF USER EDITS
# ============================================================


# ── Build predictor_cols ──────────────────────────────────────────────────────
selected <- pred_cols_avail
selected <- setdiff(selected, features_to_exclude)
selected <- union(selected,
                  intersect(features_to_force_include, pred_cols_avail))

# Auto-remove any zero-variance columns
col_vars <- apply(X_candidates[, selected, drop = FALSE], 2L, function(x) {
  x <- x[!is.na(x)]
  if (length(x) < 2L) return(0)
  sum((x - mean(x))^2) / (length(x) - 1L)
})
zero_var <- names(col_vars[col_vars == 0 | is.na(col_vars)])
if (length(zero_var) > 0L) {
  cat("Zero-variance auto-removed:\n")
  for (v in zero_var) cat(sprintf("  %s\n", v))
  cat("\n")
  selected <- setdiff(selected, zero_var)
}

predictor_cols <- selected


# ── Feature labels ────────────────────────────────────────────────────────────
# Add a label for every variable you might include.
# Section will stop with a clear error if any predictor
# is missing a label — add it here and rerun.

all_labels <- c(
  # Topographic
  slope_deg                     = "Slope (degrees)",
  aspect_deg                    = "Aspect (degrees)",
  elevation_m                   = "Elevation (m)",
  
  # Raw climate
  tmin_c                        = "Minimum Temperature (°C)",
  tmax_c                        = "Maximum Temperature (°C)",
  tmean_c                       = "Mean Temperature (°C)",
  precip_mm                     = "Precipitation (mm)",
  NDVI                          = "NDVI",
  MNDWI                         = "MNDWI",
  
  # Engineered — precipitation
  
  precip_lag1                   = "Precipitation 1-Month Lag",
  precip_lag2                   = "Precipitation 2-Month Lag",
  precip_lag3                   = "Precipitation 3-Month Lag",
  
  # Engineered — NDVI
  ndvi_lag1                    = "NDVI 1-Month Lag",
  ndvi_lag2                    = "NDVI 2-Month Lag",
  ndvi_lag3                    = "NDVI 3-Month Lag",
  
  # Engineered — tmin
  tmin_c_lag1                    = "Min Temp 1-Month Lag",
  tmin_c_lag2                    = "Min Temp 2-Month Lag",
  tmin_c_lag3                    = "Min Temp 3-Month Lag",
  
  
  # Engineered — MNDWI
  
  mndwi_lag1                    = "MNDWI 1-Month Lag",
  mndwi_lag2                    = "MNDWI 2-Month Lag",
  mndwi_lag3                    = "MNDWI 3-Month Lag",
  
  # Engineered — LWI
  precip_mm_lwi                 = "Rainfall after DLNM",
  NDVI_lwi                      = "ndvi  after DLNM",
  MNDWI_lwi                     = "mndwi  after DLNM",
  tmean_c_lwi                   = "average mean monthly temp  after DLNM",
  tmin_c_lwi                    = "average min monthly temp  after DLNM",
  
  # Livestock
  ruminant_density              = "Ruminant Density (head/km²)",
  
  # Land cover
  lc_evergreen_broadleaf_forest = "Evergreen Broadleaf Forest (prop.)",
  lc_closed_shrubland           = "Closed Shrubland (prop.)",
  lc_open_shrubland             = "Open Shrubland (prop.)",
  lc_woody_savanna              = "Woody Savanna (prop.)",
  lc_savanna                    = "Savanna (prop.)",
  lc_grassland                  = "Grassland (prop.)",
  lc_permanent_wetland          = "Permanent Wetland (prop.)",
  lc_cropland                   = "Cropland (prop.)",
  lc_urban                      = "Urban (prop.)",
  lc_cropland_natural_mosaic    = "Cropland-Natural Mosaic (prop.)",
  lc_water_bodies               = "Water Bodies (prop.)"
)

# Check every predictor has a label — stops with informative error if not
missing_labels <- predictor_cols[!predictor_cols %in% names(all_labels)]
if (length(missing_labels) > 0L) {
  stop(paste0(
    "Missing labels for the following predictor_cols:\n",
    paste0("  ", missing_labels, collapse = "\n"),
    "\nAdd them to all_labels in section 2.1b and rerun."
  ))
}

feature_labels <- all_labels[predictor_cols]
cat("All feature labels verified.\n\n")



# ── Print final predictor set ─────────────────────────────────────────────────
domains <- list(
  "Topographic"       = c("slope_deg","aspect_deg","elevation_m"),
  "Raw climate"       = c("tmin_c","tmax_c","tmean_c","precip_mm",
                          "NDVI","MNDWI"),
  "Precip engineered" = c("precip_lag1",
                          "precip_lag2","precip_lag3"),
  "NDVI engineered"   = c("ndvi_lag1", "ndvi_lag2", "ndvi_lag3"),
  "tmin engineered"   = c("tmin_c_lag1", "tmin_c_lag2", "tmin_c_lag3"),
  "MNDWI engineered"  = c("mndwi_lag1",
                          "mndwi_lag2","mndwi_lag3"),
  "Livestock"         = "ruminant_density",
  "Land cover"        = predictor_cols[grepl("^lc_", predictor_cols)]
)

cat("=== FINAL PREDICTOR SET ===\n\n")
total_shown <- 0L
for (dom in names(domains)) {
  vars_in <- intersect(domains[[dom]], predictor_cols)
  if (length(vars_in) == 0L) next
  cat(sprintf("%s (%d):\n", dom, length(vars_in)))
  for (v in vars_in) {
    cat(sprintf("  %-38s  \"%s\"\n", v, feature_labels[v]))
    total_shown <- total_shown + 1L
  }
  cat("\n")
}
cat(sprintf("TOTAL : %d predictors\n\n", length(predictor_cols)))

if (length(features_to_exclude) > 0L) {
  cat("Excluded by user:\n")
  for (v in features_to_exclude) cat(sprintf("  %s\n", v))
  cat("\n")
}

if (length(zero_var) > 0L) {
  cat("Auto-removed (zero variance):\n")
  for (v in zero_var) cat(sprintf("  %s\n", v))
  cat("\n")
}


# ── Build X_matrix ────────────────────────────────────────────────────────────
X_matrix           <- as.matrix(
  combined_complete[, predictor_cols, drop = FALSE])

storage.mode(X_matrix) <- "numeric"

na_counts <- colSums(is.na(X_matrix))
if (any(na_counts > 0L)) {
  cat("NA values found — removing incomplete rows:\n")
  for (cn in names(na_counts[na_counts > 0L]))
    cat(sprintf("  %-38s : %d NAs\n", cn, na_counts[cn]))
  complete_rows     <- complete.cases(X_matrix)
  X_matrix          <- X_matrix[complete_rows, , drop = FALSE]
  y_numeric         <- y_numeric[complete_rows]
  y                 <- y[complete_rows]
  folds             <- folds[complete_rows]
  combined_complete <- combined_complete[complete_rows, ]
  cat(sprintf("Rows after NA removal: %d\n\n", nrow(X_matrix)))
} else {
  cat("No NA values in X_matrix.\n\n")
}

# Rebuild cv_folds and temporal indices from updated vectors
cv_folds <- lapply(seq_len(N_CV_FOLDS), function(f) which(folds == f))

names(cv_folds) <- paste0("fold_", seq_len(N_CV_FOLDS))

combined_complete$date_approx <- as.Date(paste0(
  combined_complete$year, "-",
  sprintf("%02d", combined_complete$month_num), "-01"
))
train_temporal <- which(combined_complete$date_approx <=
                          as.Date(TRAIN_END_DATE))
test_temporal  <- which(combined_complete$date_approx >
                          as.Date(TRAIN_END_DATE))


# ── Save outputs ──────────────────────────────────────────────────────────────
feature_summary <- data.frame(
  variable      = names(feature_labels),
  label         = unname(feature_labels),
  domain        = sapply(names(feature_labels), function(v) {
    for (dom in names(domains))
      if (v %in% domains[[dom]]) return(dom)
    "Other"
  }),
  excluded_user = names(feature_labels) %in% features_to_exclude,
  excluded_zero = names(feature_labels) %in% zero_var,
  stringsAsFactors = FALSE
)

write.csv(feature_summary,
          file.path(dir_feat_select, "feature_selection_summary.csv"),
          row.names = FALSE)
saveRDS(predictor_cols, file.path(dir_feat_select, "predictor_cols.rds"))
saveRDS(feature_labels, file.path(dir_feat_select, "feature_labels.rds"))

cat("Saved to feature_selection/:\n")
cat("  feature_selection_summary.csv\n")
cat("  predictor_cols.rds\n")
cat("  feature_labels.rds\n\n")

.log(sprintf("Section 2.1b complete — %d predictors locked",
             length(predictor_cols)))

cat("===================================================\n")

cat("SECTION 2.1b COMPLETE\n")
cat("===================================================\n\n")
cat(sprintf("predictor_cols : %d variables\n", length(predictor_cols)))
cat(sprintf("X_matrix       : %d rows x %d cols\n",
            nrow(X_matrix), ncol(X_matrix)))
cat(sprintf("Presence : %d  |  Absence : %d\n",
            sum(y_numeric == 1L), sum(y_numeric == 0L)))
cat(sprintf("Temporal train : %d  |  test : %d\n",
            length(train_temporal), length(test_temporal)))
cat("\nProceed to section_2_2_spatial_cv_setup.R\n\n")



############################################
# SECTION 2.2 — SPATIAL CV SETUP
#
# REQUIRES: 2.1b
# PRODUCES: spatial_cv_folds.png
############################################

cat("===================================================\n")
cat("SECTION 2.2 — SPATIAL CV SETUP\n")
cat("===================================================\n\n")

required_objects <- c("cv_folds", "combined_complete", "y_numeric",
                      "folds", "N_CV_FOLDS", "topography",
                      "predictor_cols", "dir_figures", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

cat(sprintf("CV folds   : %d\n", N_CV_FOLDS))
cat(sprintf("Predictors : %d\n\n", length(predictor_cols)))

# ── Fold membership summary ───────────────────────────────────────────────────
cat("Fold membership:\n")
for (f in seq_len(N_CV_FOLDS)) {
  idx <- cv_folds[[f]]
  cat(sprintf("  Fold %d : %d total  (presence=%d  absence=%d)\n",
              f, length(idx),
              sum(y_numeric[idx] == 1L),
              sum(y_numeric[idx] == 0L)))
}
cat("\n")

# ── Fold map ──────────────────────────────────────────────────────────────────
tryCatch({
  
  fold_colors <- c("#E74C3C","#3498DB","#2ECC71","#F39C12","#9B59B6")
  pres_rows   <- combined_complete[combined_complete$pa == 1L, ]
  abs_rows    <- combined_complete[combined_complete$pa == 0L, ]
  
  png(file.path(dir_figures, "spatial_cv_folds.png"),
      width = 10, height = 8, units = "in", res = 300)
  
  terra::plot(topography[["slope_deg"]],
              col    = gray.colors(30),
              main   = sprintf(
                "Spatial CV Fold Assignment (%d folds | %d predictors)",
                N_CV_FOLDS, length(predictor_cols)),
              axes   = FALSE,
              box    = FALSE,
              legend = FALSE)
  
  for (f in seq_len(N_CV_FOLDS)) {
    af <- abs_rows[abs_rows$fold   == f, ]
    pf <- pres_rows[pres_rows$fold == f, ]
    if (nrow(af) > 0L)
      points(af$lon, af$lat,
             col = fold_colors[f], pch = 1L,  cex = 0.4)
    if (nrow(pf) > 0L)
      points(pf$lon, pf$lat,
             col = fold_colors[f], pch = 19L, cex = 0.9)
  }
  
  legend("topright",
         legend = c(paste("Fold", seq_len(N_CV_FOLDS)),
                    "Presence (filled)",
                    "Absence  (open)"),
         col    = c(fold_colors[seq_len(N_CV_FOLDS)],
                    "black", "black"),
         pch    = c(rep(19L, N_CV_FOLDS), 19L, 1L),
         cex    = 0.75,
         bg     = "white")
  
  dev.off()
  cat(sprintf("Fold map saved:\n  %s\n\n",
              file.path(dir_figures, "spatial_cv_folds.png")))
  
}, error = function(e) {
  if (dev.cur() > 1L) dev.off()
  cat(sprintf("Fold map failed: %s\n\n", e$message))
})

.log("Section 2.2 complete")

cat("===================================================\n")
cat("SECTION 2.2 COMPLETE\n")
cat("===================================================\n\n")
cat("predictor_cols, feature_labels, X_matrix all locked.\n")
cat("Ready for modelling sections.\n")
cat("\nProceed to section_2_3a_rf_modeling.R\n\n")





############################################
# SECTION 2.3a — RANDOM FOREST
#
# REQUIRES: 2.1b (X_matrix, predictor_cols,
#                  y, y_numeric, folds,
#                  cv_folds, N_CV_FOLDS)
# PRODUCES:
#   best_rf   — optimal hyperparameters
#   final_rf  — trained model
############################################

cat("===================================================\n")
cat("SECTION 2.3a — RANDOM FOREST\n")
cat("===================================================\n\n")

required_objects <- c("X_matrix", "y", "y_numeric", "folds",
                      "cv_folds", "N_CV_FOLDS", "predictor_cols",
                      "GLOBAL_SEED", "dir_models", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

set.seed(GLOBAL_SEED)
p <- ncol(X_matrix)
cat(sprintf("Training RF on %d rows x %d predictors\n\n",
            nrow(X_matrix), p))


# ── CV function ───────────────────────────────────────────────────────────────
rf_cv_function <- function(ntree, mtry, nodesize, maxnodes) {
  
  ntree    <- max(50L,  min(1000L, round(ntree)))
  mtry     <- max(1L,   min(p,     round(mtry)))
  nodesize <- max(1L,   min(20L,   round(nodesize)))
  maxnodes <- max(5L,   min(100L,  round(maxnodes)))
  
  fold_aucs <- numeric(N_CV_FOLDS)
  
  for (f in seq_len(N_CV_FOLDS)) {
    tr_idx <- which(folds != f)
    te_idx <- cv_folds[[f]]
    if (length(tr_idx) < 10L || length(te_idx) < 5L) {
      fold_aucs[f] <- 0.5; next
    }
    tryCatch({
      m   <- randomForest::randomForest(
        x        = X_matrix[tr_idx, ],
        y        = y[tr_idx],
        ntree    = ntree,
        mtry     = mtry,
        nodesize = nodesize,
        maxnodes = maxnodes,
        do.trace = FALSE)
      pp  <- predict(m, X_matrix[te_idx, ], type = "prob")[, "1"]
      obs <- as.numeric(as.character(y[te_idx]))
      if (length(unique(obs)) < 2L || any(is.na(pp))) {
        fold_aucs[f] <- 0.5; next
      }
      fold_aucs[f] <- as.numeric(
        pROC::auc(pROC::roc(obs, pp, quiet = TRUE)))
    }, error = function(e) fold_aucs[f] <<- 0.5)
  }
  
  mean_auc <- mean(fold_aucs, na.rm = TRUE)
  if (!is.finite(mean_auc)) mean_auc <- 0.5
  list(Score = mean_auc, Pred = 0)
}


# ── Bayesian optimisation ─────────────────────────────────────────────────────
rf_bounds <- list(
  ntree    = c(100L,  500L),
  mtry     = c(2L,    max(2L, floor(sqrt(p)) + 2L)),
  nodesize = c(1L,    10L),
  maxnodes = c(10L,   50L)
)

cat(sprintf("RF search bounds: ntree [%d,%d] | mtry [%d,%d] | ",
            rf_bounds$ntree[1],    rf_bounds$ntree[2],
            rf_bounds$mtry[1],     rf_bounds$mtry[2]))
cat(sprintf("nodesize [%d,%d] | maxnodes [%d,%d]\n\n",
            rf_bounds$nodesize[1], rf_bounds$nodesize[2],
            rf_bounds$maxnodes[1], rf_bounds$maxnodes[2]))

set.seed(GLOBAL_SEED)
rf_bayes <- tryCatch(
  rBayesianOptimization::BayesianOptimization(
    FUN         = rf_cv_function,
    bounds      = rf_bounds,
    init_points = 8L,
    n_iter      = 12L,
    acq         = "ucb",
    kappa       = 2.576,
    verbose     = TRUE
  ),
  error = function(e) {
    cat(sprintf("Bayesian optimisation failed: %s\n", e$message))
    cat("Using safe defaults.\n\n")
    list(
      Best_Par   = c(ntree=300, mtry=max(2,floor(sqrt(p))),
                     nodesize=5, maxnodes=25),
      Best_Value = NA_real_,
      History    = data.frame()
    )
  }
)

best_rf <- rf_bayes$Best_Par

cat(sprintf("\nBest RF: ntree=%d  mtry=%d  nodesize=%d  maxnodes=%d\n",
            round(best_rf[["ntree"]]),
            round(best_rf[["mtry"]]),
            round(best_rf[["nodesize"]]),
            round(best_rf[["maxnodes"]])))
if (!is.na(rf_bayes$Best_Value))
  cat(sprintf("Best CV AUC: %.4f\n\n", rf_bayes$Best_Value))

# Save optimisation results
saveRDS(rf_bayes,
        file.path(dir_models, "rf_bayesian_optimization.rds"))
write.csv(
  data.frame(parameter     = names(best_rf),
             optimal_value = as.numeric(best_rf),
             best_cv_auc   = rf_bayes$Best_Value),
  file.path(dir_models, "rf_optimal_hyperparameters.csv"),
  row.names = FALSE
)

# Optimisation progress plot
tryCatch({
  hist_rf <- rf_bayes$History
  if (!is.null(hist_rf) && nrow(hist_rf) > 0L) {
    val_col <- intersect(c("Value","Score"), names(hist_rf))[1L]
    if (!is.na(val_col)) {
      png(file.path(dir_models, "rf_optimization_progress.png"),
          width = 10, height = 5, units = "in", res = 300)
      plot(seq_len(nrow(hist_rf)), hist_rf[[val_col]],
           type = "b", pch = 19, col = "#2E86C1",
           xlab = "Round", ylab = "CV AUC",
           main = "RF Bayesian Optimisation Progress")
      abline(h = max(hist_rf[[val_col]], na.rm=TRUE),
             col = "#E74C3C", lty = 2)
      dev.off()
    }
  }
}, error = function(e) {
  if (dev.cur() > 1L) dev.off()
})


# ── Train final RF on full data ───────────────────────────────────────────────
cat("Training final RF on full dataset...\n")

set.seed(GLOBAL_SEED)
final_rf <- tryCatch(
  randomForest::randomForest(
    x          = X_matrix,
    y          = y,
    ntree      = as.integer(round(best_rf[["ntree"]])),
    mtry       = as.integer(round(best_rf[["mtry"]])),
    nodesize   = as.integer(round(best_rf[["nodesize"]])),
    maxnodes   = as.integer(round(best_rf[["maxnodes"]])),
    importance = TRUE,
    do.trace   = FALSE
  ),
  error = function(e) {
    cat(sprintf("RF training failed: %s\n", e$message))
    NULL
  }
)

if (!is.null(final_rf)) {
  oob_err <- round(tail(final_rf$err.rate[, "OOB"], 1L), 4L)
  cat(sprintf("RF trained: ntree=%d  mtry=%d  OOB error=%.4f\n\n",
              final_rf$ntree, final_rf$mtry, oob_err))
  saveRDS(final_rf, file.path(dir_models, "final_rf.rds"))
  cat(sprintf("Model saved: %s\n\n",
              file.path(dir_models, "final_rf.rds")))
} else {
  cat("RF training failed — final_rf is NULL\n\n")
}

.log(sprintf("Section 2.3a complete — RF CV AUC: %.4f",
             if (!is.na(rf_bayes$Best_Value)) rf_bayes$Best_Value else 0))

cat("===================================================\n")
cat("SECTION 2.3a COMPLETE — RANDOM FOREST\n")
cat("===================================================\n\n")
cat("Proceed to section_2_3b_xgboost.R\n\n")





############################################
# SECTION 2.3b — XGBOOST
#
# REQUIRES: 2.1b
# PRODUCES:
#   best_xgb  — optimal hyperparameters
#   final_xgb — trained model
############################################

cat("===================================================\n")
cat("SECTION 2.3b — XGBOOST\n")
cat("===================================================\n\n")

required_objects <- c("X_matrix", "y", "y_numeric", "folds",
                      "cv_folds", "N_CV_FOLDS", "GLOBAL_SEED",
                      "dir_models", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

set.seed(GLOBAL_SEED)
p <- ncol(X_matrix)
cat(sprintf("Training XGB on %d rows x %d predictors\n\n",
            nrow(X_matrix), p))


# ── CV function ───────────────────────────────────────────────────────────────
xgb_cv_function <- function(max_depth, eta, subsample,
                            colsample_bytree, min_child_weight, gamma) {
  
  max_depth        <- max(2L,    min(15L,  round(max_depth)))
  eta              <- max(0.01,  min(0.3,  eta))
  subsample        <- max(0.5,   min(1.0,  subsample))
  colsample_bytree <- max(0.5,   min(1.0,  colsample_bytree))
  min_child_weight <- max(1L,    min(20L,  round(min_child_weight)))
  gamma            <- max(0,     min(5,    gamma))
  
  fold_aucs <- numeric(N_CV_FOLDS)
  
  for (f in seq_len(N_CV_FOLDS)) {
    tr_idx <- which(folds != f)
    te_idx <- cv_folds[[f]]
    if (length(tr_idx) < 10L || length(te_idx) < 5L) {
      fold_aucs[f] <- 0.5; next
    }
    tryCatch({
      dtr <- xgboost::xgb.DMatrix(data  = X_matrix[tr_idx, ],
                                  label = y_numeric[tr_idx])
      dte <- xgboost::xgb.DMatrix(data  = X_matrix[te_idx, ],
                                  label = y_numeric[te_idx])
      m   <- xgboost::xgb.train(
        params = list(
          objective        = "binary:logistic",
          eval_metric      = "auc",
          max_depth        = max_depth,
          eta              = eta,
          subsample        = subsample,
          colsample_bytree = colsample_bytree,
          min_child_weight = min_child_weight,
          gamma            = gamma,
          nthread          = 1L
        ),
        data                  = dtr,
        nrounds               = 500L,
        watchlist             = list(test = dte),
        early_stopping_rounds = 20L,
        maximize              = TRUE,
        verbose               = 0L
      )
      pp  <- predict(m, dte,
                     iteration_range = c(1L, m$best_iteration))
      obs <- y_numeric[te_idx]
      if (length(unique(obs)) < 2L || any(is.na(pp))) {
        fold_aucs[f] <- 0.5; next
      }
      fold_aucs[f] <- as.numeric(
        pROC::auc(pROC::roc(obs, pp, quiet = TRUE)))
    }, error = function(e) fold_aucs[f] <<- 0.5)
  }
  
  mean_auc <- mean(fold_aucs, na.rm = TRUE)
  if (!is.finite(mean_auc)) mean_auc <- 0.5
  list(Score = mean_auc, Pred = 0)
}


# ── Bayesian optimisation ─────────────────────────────────────────────────────
xgb_bounds <- list(
  max_depth        = c(3L,   8L),
  eta              = c(0.01, 0.2),
  subsample        = c(0.6,  1.0),
  colsample_bytree = c(0.6,  1.0),
  min_child_weight = c(1L,   7L),
  gamma            = c(0.0,  2.0)
)

cat("XGB search bounds:\n")
for (nm in names(xgb_bounds))
  cat(sprintf("  %-20s : [%.2f, %.2f]\n",
              nm, xgb_bounds[[nm]][1], xgb_bounds[[nm]][2]))
cat("\n")

set.seed(GLOBAL_SEED)
xgb_bayes <- tryCatch(
  rBayesianOptimization::BayesianOptimization(
    FUN         = xgb_cv_function,
    bounds      = xgb_bounds,
    init_points = 8L,
    n_iter      = 12L,
    acq         = "ucb",
    kappa       = 2.576,
    verbose     = TRUE
  ),
  error = function(e) {
    cat(sprintf("Bayesian optimisation failed: %s\n", e$message))
    cat("Using safe defaults.\n\n")
    list(
      Best_Par = c(max_depth=6, eta=0.1, subsample=0.8,
                   colsample_bytree=0.8, min_child_weight=3, gamma=0.1),
      Best_Value = NA_real_,
      History    = data.frame()
    )
  }
)

best_xgb <- xgb_bayes$Best_Par

cat(sprintf(paste0("\nBest XGB: max_depth=%d  eta=%.3f  subsample=%.2f",
                   "  colsample=%.2f  min_child=%d  gamma=%.3f\n"),
            round(best_xgb[["max_depth"]]),
            best_xgb[["eta"]],
            best_xgb[["subsample"]],
            best_xgb[["colsample_bytree"]],
            round(best_xgb[["min_child_weight"]]),
            best_xgb[["gamma"]]))
if (!is.na(xgb_bayes$Best_Value))
  cat(sprintf("Best CV AUC: %.4f\n\n", xgb_bayes$Best_Value))

saveRDS(xgb_bayes,
        file.path(dir_models, "xgb_bayesian_optimization.rds"))
write.csv(
  data.frame(parameter     = names(best_xgb),
             optimal_value = as.numeric(best_xgb),
             best_cv_auc   = xgb_bayes$Best_Value),
  file.path(dir_models, "xgb_optimal_hyperparameters.csv"),
  row.names = FALSE
)

tryCatch({
  hist_xgb <- xgb_bayes$History
  if (!is.null(hist_xgb) && nrow(hist_xgb) > 0L) {
    val_col <- intersect(c("Value","Score"), names(hist_xgb))[1L]
    if (!is.na(val_col)) {
      png(file.path(dir_models, "xgb_optimization_progress.png"),
          width = 10, height = 5, units = "in", res = 300)
      plot(seq_len(nrow(hist_xgb)), hist_xgb[[val_col]],
           type = "b", pch = 19, col = "#28B463",
           xlab = "Round", ylab = "CV AUC",
           main = "XGB Bayesian Optimisation Progress")
      abline(h = max(hist_xgb[[val_col]], na.rm=TRUE),
             col = "#E74C3C", lty = 2)
      dev.off()
    }
  }
}, error = function(e) {
  if (dev.cur() > 1L) dev.off()
})


# ── Train final XGBoost on full data ─────────────────────────────────────────
cat("Training final XGBoost on full dataset...\n")

set.seed(GLOBAL_SEED)
final_xgb <- tryCatch({
  dtrain <- xgboost::xgb.DMatrix(data  = X_matrix,
                                 label = y_numeric)
  # Use 20% of training data as internal validation for early stopping
  set.seed(GLOBAL_SEED)
  val_idx    <- sample(nrow(X_matrix), floor(nrow(X_matrix) * 0.2))
  dval       <- xgboost::xgb.DMatrix(
    data  = X_matrix[val_idx, ],
    label = y_numeric[val_idx])
  
  xgboost::xgb.train(
    params = list(
      objective        = "binary:logistic",
      eval_metric      = "auc",
      max_depth        = as.integer(round(best_xgb[["max_depth"]])),
      eta              = as.numeric(best_xgb[["eta"]]),
      subsample        = as.numeric(best_xgb[["subsample"]]),
      colsample_bytree = as.numeric(best_xgb[["colsample_bytree"]]),
      min_child_weight = as.integer(round(best_xgb[["min_child_weight"]])),
      gamma            = as.numeric(best_xgb[["gamma"]]),
      nthread          = max(1L, parallel::detectCores() - 1L)
    ),
    data                  = dtrain,
    nrounds               = 1000L,
    watchlist             = list(val = dval),
    early_stopping_rounds = 30L,
    maximize              = TRUE,
    verbose               = 0L
  )
}, error = function(e) {
  cat(sprintf("XGBoost training failed: %s\n", e$message))
  NULL
})

if (!is.null(final_xgb)) {
  cat(sprintf("XGB trained: best_iteration=%d\n\n",
              final_xgb$best_iteration))
  saveRDS(final_xgb, file.path(dir_models, "final_xgb.rds"))
  xgboost::xgb.save(final_xgb,
                    file.path(dir_models, "final_xgb.model"))
  cat(sprintf("Model saved: %s\n\n",
              file.path(dir_models, "final_xgb.rds")))
} else {
  cat("XGBoost training failed — final_xgb is NULL\n\n")
}

.log(sprintf("Section 2.3b complete — XGB CV AUC: %.4f",
             if (!is.na(xgb_bayes$Best_Value)) xgb_bayes$Best_Value else 0))

cat("===================================================\n")
cat("SECTION 2.3b COMPLETE — XGBOOST\n")
cat("===================================================\n\n")
cat("Proceed to section_2_3c_brt_modeling.R\n\n")




############################################
# SECTION 2.3c — BRT (BOOSTED REGRESSION TREES)
#
# Bayesian optimisation over tree_complexity,
# learning_rate, bag_fraction using fast
# gbm::gbm() inside the CV loop (not gbm.step
# which is too slow for optimisation).
# Final model trained with dismo::gbm.step
# using optimal parameters to get auto tree
# number selection.
#
# REQUIRES: 2.1b
# PRODUCES:
#   best_brt_params — optimal hyperparameters
#   final_brt       — trained model
############################################

cat("===================================================\n")
cat("SECTION 2.3c — BRT\n")
cat("===================================================\n\n")

required_objects <- c("X_matrix", "y", "y_numeric", "folds",
                      "cv_folds", "N_CV_FOLDS", "predictor_cols",
                      "GLOBAL_SEED", "dir_models", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

set.seed(GLOBAL_SEED)
cat(sprintf("Training BRT on %d rows x %d predictors\n\n",
            nrow(X_matrix), ncol(X_matrix)))


# ── CV function using fast gbm ────────────────────────────────────────────────
brt_cv_function <- function(tree_complexity, learning_rate, bag_fraction) {
  
  tree_complexity <- max(2L,   min(5L,   round(tree_complexity)))
  learning_rate   <- max(0.001, min(0.05, learning_rate))
  bag_fraction    <- max(0.5,  min(0.9,  bag_fraction))
  
  fold_aucs <- numeric(N_CV_FOLDS)
  
  for (f in seq_len(N_CV_FOLDS)) {
    tr_idx <- which(folds != f)
    te_idx <- cv_folds[[f]]
    if (length(tr_idx) < 10L || length(te_idx) < 5L) {
      fold_aucs[f] <- 0.5; next
    }
    tryCatch({
      brt_df    <- as.data.frame(X_matrix[tr_idx, ])
      brt_df$pa <- y_numeric[tr_idx]
      
      m <- gbm::gbm(
        formula           = pa ~ .,
        data              = brt_df,
        distribution      = "bernoulli",
        n.trees           = 1000L,
        interaction.depth = tree_complexity,
        shrinkage         = learning_rate,
        bag.fraction      = bag_fraction,
        n.minobsinnode    = 10L,
        verbose           = FALSE
      )
      
      pp  <- predict(m, newdata = as.data.frame(X_matrix[te_idx, ]),
                     n.trees = 1000L, type = "response")
      obs <- y_numeric[te_idx]
      
      if (length(unique(obs)) < 2L || any(is.na(pp))) {
        fold_aucs[f] <- 0.5; next
      }
      fold_aucs[f] <- as.numeric(
        pROC::auc(pROC::roc(obs, pp, quiet = TRUE)))
      
    }, error = function(e) fold_aucs[f] <<- 0.5)
  }
  
  mean_auc <- mean(fold_aucs, na.rm = TRUE)
  if (!is.finite(mean_auc)) mean_auc <- 0.5
  list(Score = mean_auc, Pred = 0)
}


# ── Bayesian optimisation ─────────────────────────────────────────────────────
brt_bounds <- list(
  tree_complexity = c(2L,    5L),
  learning_rate   = c(0.001, 0.05),
  bag_fraction    = c(0.5,   0.9)
)

cat("BRT search bounds:\n")
for (nm in names(brt_bounds))
  cat(sprintf("  %-18s : [%.3f, %.3f]\n",
              nm, brt_bounds[[nm]][1], brt_bounds[[nm]][2]))
cat("\n")

set.seed(GLOBAL_SEED)
brt_bayes <- tryCatch(
  rBayesianOptimization::BayesianOptimization(
    FUN         = brt_cv_function,
    bounds      = brt_bounds,
    init_points = 6L,
    n_iter      = 10L,
    acq         = "ucb",
    kappa       = 2.576,
    verbose     = TRUE
  ),
  error = function(e) {
    cat(sprintf("Bayesian optimisation failed: %s\n", e$message))
    cat("Using safe defaults.\n\n")
    list(
      Best_Par = c(tree_complexity = 3,
                   learning_rate   = 0.01,
                   bag_fraction    = 0.75),
      Best_Value = NA_real_,
      History    = data.frame()
    )
  }
)

best_brt_params <- brt_bayes$Best_Par

BRT_TREE_COMPLEXITY <- as.integer(round(best_brt_params[["tree_complexity"]]))
BRT_LEARNING_RATE   <- as.numeric(best_brt_params[["learning_rate"]])
BRT_BAG_FRACTION    <- as.numeric(best_brt_params[["bag_fraction"]])

cat(sprintf(
  "\nBest BRT: tree_complexity=%d  learning_rate=%.4f  bag_fraction=%.2f\n",
  BRT_TREE_COMPLEXITY, BRT_LEARNING_RATE, BRT_BAG_FRACTION))
if (!is.na(brt_bayes$Best_Value))
  cat(sprintf("Best CV AUC: %.4f\n\n", brt_bayes$Best_Value))

saveRDS(brt_bayes,
        file.path(dir_models, "brt_bayesian_optimization.rds"))
write.csv(
  data.frame(parameter     = names(best_brt_params),
             optimal_value = as.numeric(best_brt_params),
             best_cv_auc   = brt_bayes$Best_Value),
  file.path(dir_models, "brt_optimal_hyperparameters.csv"),
  row.names = FALSE
)

tryCatch({
  hist_brt <- brt_bayes$History
  if (!is.null(hist_brt) && nrow(hist_brt) > 0L) {
    val_col <- intersect(c("Value","Score"), names(hist_brt))[1L]
    if (!is.na(val_col)) {
      png(file.path(dir_models, "brt_optimization_progress.png"),
          width = 10, height = 5, units = "in", res = 300)
      plot(seq_len(nrow(hist_brt)), hist_brt[[val_col]],
           type = "b", pch = 19, col = "#D94801",
           xlab = "Round", ylab = "CV AUC",
           main = "BRT Bayesian Optimisation Progress")
      abline(h = max(hist_brt[[val_col]], na.rm = TRUE),
             col = "#E74C3C", lty = 2)
      dev.off()
    }
  }
}, error = function(e) {
  if (dev.cur() > 1L) dev.off()
})


# ── Train final BRT with gbm.step ─────────────────────────────────────────────
cat("Training final BRT with dismo::gbm.step...\n")
cat("(gbm.step selects optimal n.trees via its own CV)\n\n")

set.seed(GLOBAL_SEED)
brt_train_df        <- as.data.frame(X_matrix)
brt_train_df$pa     <- y_numeric
brt_x_cols          <- which(names(brt_train_df) %in% predictor_cols)
brt_y_col           <- which(names(brt_train_df) == "pa")

final_brt <- tryCatch(
  dismo::gbm.step(
    data             = brt_train_df,
    gbm.x            = brt_x_cols,
    gbm.y            = brt_y_col,
    family           = "bernoulli",
    tree.complexity  = BRT_TREE_COMPLEXITY,
    learning.rate    = BRT_LEARNING_RATE,
    bag.fraction     = BRT_BAG_FRACTION,
    n.folds          = 5L,
    n.minobsinnode   = 10L,
    plot.main        = FALSE,
    verbose          = FALSE,
    silent           = TRUE
  ),
  error = function(e) {
    cat(sprintf("gbm.step failed: %s\nFalling back to gbm::gbm\n\n",
                e$message))
    tryCatch({
      fb <- gbm::gbm(
        formula           = pa ~ .,
        data              = brt_train_df[, c(predictor_cols, "pa")],
        distribution      = "bernoulli",
        n.trees           = 1000L,
        interaction.depth = BRT_TREE_COMPLEXITY,
        shrinkage         = BRT_LEARNING_RATE,
        bag.fraction      = BRT_BAG_FRACTION,
        cv.folds          = 5L,
        verbose           = FALSE
      )
      best_n <- gbm::gbm.perf(fb, method = "cv", plot.it = FALSE)
      fb$gbm.call <- list(best.trees = best_n)
      fb
    }, error = function(e2) {
      cat(sprintf("Fallback also failed: %s\n", e2$message))
      NULL
    })
  }
)

if (!is.null(final_brt)) {
  best_n <- if (!is.null(final_brt$gbm.call$best.trees))
    final_brt$gbm.call$best.trees else NA
  cat(sprintf("BRT trained: best.trees=%s\n\n",
              if (!is.na(best_n)) best_n else "unknown"))
  saveRDS(final_brt, file.path(dir_models, "final_brt.rds"))
  cat(sprintf("Model saved: %s\n\n",
              file.path(dir_models, "final_brt.rds")))
} else {
  cat("BRT training failed — final_brt is NULL\n\n")
}

.log(sprintf("Section 2.3c complete — BRT CV AUC: %.4f",
             if (!is.na(brt_bayes$Best_Value)) brt_bayes$Best_Value else 0))

cat("===================================================\n")
cat("SECTION 2.3c COMPLETE — BRT\n")
cat("===================================================\n\n")
cat(sprintf("RF   available: %s\n", !is.null(final_rf)))
cat(sprintf("XGB  available: %s\n", !is.null(final_xgb)))
cat(sprintf("BRT  available: %s\n", !is.null(final_brt)))
cat("\nProceed to section_2_4_ensemble.R\n\n")





############################################
# SECTION 2.4 — ENSEMBLE MODELLING
# REQUIRES: final_rf, final_xgb, final_brt,
#   X_matrix, y, y_numeric, folds, cv_folds,
#   N_CV_FOLDS, best_rf, best_xgb,
#   best_brt_params, predictor_cols,
#   GLOBAL_SEED, dir_models, .log
#
# REVISED: the DEPLOYED ensemble is the UNWEIGHTED
#   mean of the base learners. Softmax weights are
#   still computed and saved as a DIAGNOSTIC only
#   (ensemble_weights.csv) so the fold AUCs remain
#   on record, but they no longer drive any
#   prediction consumed downstream.
#   - predict_ensemble() defaults to "unweighted".
#   - ensemble_unweighted is the canonical column.
############################################

cat("===================================================\n")
cat("SECTION 2.4 — ENSEMBLE MODELLING (UNWEIGHTED)\n")
cat("===================================================\n\n")

required_objects <- c("X_matrix","y","y_numeric","folds","cv_folds",
                      "N_CV_FOLDS","predictor_cols","final_rf","final_xgb",
                      "best_rf","best_xgb","GLOBAL_SEED","dir_models",".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

set.seed(GLOBAL_SEED)

# Helper — defined first so all blocks below can use it
coalesce_numeric <- function(x, y) ifelse(is.na(x), y, x)

# ── Model availability ────────────────────────────────────────────────────────
models_available <- c(
  RF      = !is.null(final_rf),
  XGBoost = !is.null(final_xgb),
  BRT     = exists("final_brt") && !is.null(final_brt)
)
cat("Models available:", paste(names(models_available)[models_available],
                               collapse = ", "), "\n\n")
if (sum(models_available) < 2L)
  stop("At least 2 models required for ensemble.")

n          <- nrow(X_matrix)
active_mods <- names(models_available)[models_available]

# ── OOF prediction matrix ─────────────────────────────────────────────────────
oof       <- matrix(NA_real_, nrow = n, ncol = length(active_mods),
                    dimnames = list(NULL, active_mods))
fold_aucs <- matrix(NA_real_, nrow = N_CV_FOLDS, ncol = length(active_mods),
                    dimnames = list(paste0("fold_",seq_len(N_CV_FOLDS)),
                                    active_mods))

for (f in seq_len(N_CV_FOLDS)) {
  cat(sprintf("  Fold %d/%d\n", f, N_CV_FOLDS))
  te  <- cv_folds[[f]]
  tr  <- setdiff(seq_len(n), te)
  if (length(tr) < 20L || length(te) < 5L) next
  
  Xtr <- X_matrix[tr,]; Xte <- X_matrix[te,]
  ytr <- y[tr];         ytr_n <- y_numeric[tr]; yte_n <- y_numeric[te]
  
  if (models_available["RF"]) tryCatch({
    m  <- randomForest::randomForest(
      x=Xtr, y=ytr,
      ntree    = as.integer(round(best_rf[["ntree"]])),
      mtry     = as.integer(round(best_rf[["mtry"]])),
      nodesize = as.integer(round(best_rf[["nodesize"]])),
      maxnodes = as.integer(round(best_rf[["maxnodes"]])),
      do.trace = FALSE)
    pp <- predict(m, Xte, type="prob")[,"1"]
    oof[te,"RF"] <- pp
    if (length(unique(yte_n))==2L)
      fold_aucs[f,"RF"] <- as.numeric(
        pROC::auc(pROC::roc(yte_n, pp, quiet=TRUE)))
  }, error=function(e) cat(sprintf("    RF fold %d: %s\n",f,e$message)))
  
  if (models_available["XGBoost"]) tryCatch({
    dtr <- xgboost::xgb.DMatrix(data=Xtr, label=ytr_n)
    dte <- xgboost::xgb.DMatrix(data=Xte)
    m   <- xgboost::xgb.train(
      params=list(objective="binary:logistic",eval_metric="auc",
                  max_depth=as.integer(round(best_xgb[["max_depth"]])),
                  eta=as.numeric(best_xgb[["eta"]]),
                  subsample=as.numeric(best_xgb[["subsample"]]),
                  colsample_bytree=as.numeric(best_xgb[["colsample_bytree"]]),
                  min_child_weight=as.integer(round(best_xgb[["min_child_weight"]])),
                  gamma=as.numeric(best_xgb[["gamma"]]),nthread=1L),
      data=dtr,
      nrounds=max(50L, as.integer(final_xgb$best_iteration)),
      verbose=0L)
    pp <- predict(m, dte)
    oof[te,"XGBoost"] <- pp
    if (length(unique(yte_n))==2L)
      fold_aucs[f,"XGBoost"] <- as.numeric(
        pROC::auc(pROC::roc(yte_n, pp, quiet=TRUE)))
  }, error=function(e) cat(sprintf("    XGB fold %d: %s\n",f,e$message)))
  
  if (models_available["BRT"]) tryCatch({
    bdf       <- as.data.frame(Xtr); bdf$pa <- ytr_n
    xcols     <- which(names(bdf) %in% predictor_cols)
    ycol      <- which(names(bdf) == "pa")
    m         <- dismo::gbm.step(
      data=bdf, gbm.x=xcols, gbm.y=ycol,
      family="bernoulli",
      tree.complexity=as.integer(round(best_brt_params[["tree_complexity"]])),
      learning.rate=as.numeric(best_brt_params[["learning_rate"]]),
      bag.fraction=as.numeric(best_brt_params[["bag_fraction"]]),
      n.folds=3L, plot.main=FALSE, verbose=FALSE, silent=TRUE)
    if (!is.null(m)) {
      pp <- as.numeric(predict(m, newdata=as.data.frame(Xte),
                               n.trees=m$gbm.call$best.trees, type="response"))
      oof[te,"BRT"] <- pp
      if (length(unique(yte_n))==2L)
        fold_aucs[f,"BRT"] <- as.numeric(
          pROC::auc(pROC::roc(yte_n, pp, quiet=TRUE)))
    }
  }, error=function(e) cat(sprintf("    BRT fold %d: %s\n",f,e$message)))
}

cat("\nFold AUCs:\n"); print(round(fold_aucs, 4))

# ── Softmax weights — DIAGNOSTIC ONLY (not used for prediction) ───────────────
# Retained so the per-model CV AUCs and the weights they would imply stay on
# record for the supplement. The deployed ensemble below is the UNWEIGHTED mean.
mean_cv_auc <- colMeans(fold_aucs, na.rm=TRUE)
mean_cv_auc[!is.finite(mean_cv_auc)] <- 0.5
softmax_w   <- exp(mean_cv_auc) / sum(exp(mean_cv_auc))

cat("\nDiagnostic softmax weights (NOT applied to predictions):\n")
for (mn in names(softmax_w))
  cat(sprintf("  %-8s AUC=%.4f  w=%.4f\n", mn, mean_cv_auc[mn], softmax_w[mn]))

ensemble_weights <- data.frame(model=names(softmax_w),
                               mean_cv_auc=as.numeric(mean_cv_auc),
                               weight=as.numeric(softmax_w),
                               stringsAsFactors=FALSE)
write.csv(ensemble_weights, file.path(dir_models,"ensemble_weights.csv"),
          row.names=FALSE)

# ── OOF ensemble probabilities (UNWEIGHTED canonical) ─────────────────────────
oof_unw <- rowMeans(oof, na.rm=TRUE)
oof_unw[is.nan(oof_unw)] <- NA_real_

# Weighted version kept only as a diagnostic column
oof_w <- rep(0, n)
for (mn in active_mods) {
  cv <- oof[, mn]; cv[is.na(cv)] <- 0.5
  oof_w <- oof_w + softmax_w[mn] * cv
}

oof_df <- as.data.frame(oof)
oof_df$ensemble_unweighted <- oof_unw   # <-- canonical
oof_df$ensemble_weighted   <- oof_w     # <-- diagnostic
oof_df$y_true              <- y_numeric
saveRDS(oof_df, file.path(dir_models,"oof_predictions.rds"))

cat("\nOOF AUC summary (ensemble_unweighted is canonical):\n")
for (col in setdiff(names(oof_df),"y_true")) {
  pp <- oof_df[[col]]; valid <- !is.na(pp)
  if (sum(valid)<10L || length(unique(y_numeric[valid]))<2L) next
  auc_val <- tryCatch(
    as.numeric(pROC::auc(pROC::roc(y_numeric[valid],pp[valid],quiet=TRUE))),
    error=function(e) NA_real_)
  cat(sprintf("  %-25s : %.4f\n", col, auc_val))
}

# ── Full-data predictions ─────────────────────────────────────────────────────
cat("\nFull-data predictions...\n")
p_rf  <- tryCatch(predict(final_rf,  X_matrix, type="prob")[,"1"],
                  error=function(e) rep(NA_real_,n))
p_xgb <- tryCatch(predict(final_xgb, xgboost::xgb.DMatrix(data=X_matrix)),
                  error=function(e) rep(NA_real_,n))
p_brt <- if (models_available["BRT"])
  tryCatch(as.numeric(predict(final_brt, newdata=as.data.frame(X_matrix),
                              n.trees=final_brt$gbm.call$best.trees,
                              type="response")),
           error=function(e) rep(NA_real_,n)) else rep(NA_real_,n)

pred_list <- list(RF=p_rf, XGBoost=p_xgb, BRT=p_brt)
pred_list <- pred_list[!sapply(pred_list, function(p) all(is.na(p)))]
pred_mat  <- do.call(cbind, pred_list)

# Canonical ensemble = UNWEIGHTED mean across available base learners
ensemble_preds_unweighted <- rowMeans(pred_mat, na.rm=TRUE)

# Weighted version kept only as a diagnostic column
w_active                <- softmax_w[colnames(pred_mat)]
w_active                <- w_active / sum(w_active)
ensemble_preds_weighted <- as.numeric(pred_mat %*% w_active)

# Uncertainty = dispersion across base learners (unchanged)
row_sd   <- apply(pred_mat, 1L, sd,   na.rm=TRUE)
row_mean <- apply(pred_mat, 1L, mean, na.rm=TRUE)
ensemble_uncertainty <- ifelse(row_mean > 0, row_sd / row_mean, NA_real_)

ensemble_preds_train <- data.frame(
  y_numeric           = y_numeric,
  RF                  = p_rf,
  XGBoost             = p_xgb,
  BRT                 = p_brt,
  ensemble_unweighted = ensemble_preds_unweighted,   # <-- canonical
  ensemble_weighted   = ensemble_preds_weighted,     # <-- diagnostic
  uncertainty_cv      = ensemble_uncertainty,
  stringsAsFactors    = FALSE)
saveRDS(ensemble_preds_train,
        file.path(dir_models,"ensemble_predictions_train.rds"))

cat(sprintf("Rows: %d | unweighted mean=%.4f | uncertainty mean=%.4f\n",
            n, mean(ensemble_preds_unweighted,na.rm=TRUE),
            mean(ensemble_uncertainty,na.rm=TRUE)))

# ── predict_ensemble() helper ─────────────────────────────────────────────────
# Default is UNWEIGHTED — any downstream call predict_ensemble(new_mat) with no
# type= returns the unweighted mean. "weighted" remains available for diagnostics.
predict_ensemble <- function(new_mat,
                             type=c("unweighted","weighted","both")) {
  type <- match.arg(type)
  pl   <- list()
  if (!is.null(final_rf))
    pl[["RF"]] <- tryCatch(predict(final_rf,new_mat,type="prob")[,"1"],
                           error=function(e) rep(NA_real_,nrow(new_mat)))
  if (!is.null(final_xgb))
    pl[["XGBoost"]] <- tryCatch(
      predict(final_xgb, xgboost::xgb.DMatrix(data=new_mat)),
      error=function(e) rep(NA_real_,nrow(new_mat)))
  if (exists("final_brt") && !is.null(final_brt))
    pl[["BRT"]] <- tryCatch(
      as.numeric(predict(final_brt, newdata=as.data.frame(new_mat),
                         n.trees=final_brt$gbm.call$best.trees,
                         type="response")),
      error=function(e) rep(NA_real_,nrow(new_mat)))
  avail <- names(pl)[!sapply(pl, function(p) all(is.na(p)))]
  if (length(avail)==0L) return(rep(NA_real_,nrow(new_mat)))
  mat  <- do.call(cbind, pl[avail])
  outu <- rowMeans(mat, na.rm=TRUE)                    # canonical unweighted
  ww   <- softmax_w[avail]; ww <- ww/sum(ww)
  outw <- as.numeric(mat %*% ww)                       # diagnostic weighted
  if (type=="unweighted") return(outu)
  if (type=="weighted")   return(outw)
  list(unweighted=outu, weighted=outw)
}
cat("predict_ensemble() ready (default = unweighted).\n")

.log(sprintf("Section 2.4 complete — UNWEIGHTED ensemble; diagnostic softmax: %s",
             paste(sprintf("%s=%.3f",names(softmax_w),softmax_w),collapse=",")))

cat("===================================================\n")
cat("SECTION 2.4 COMPLETE\n")
cat("Proceed to section_2_5_variable_importance.R\n")
cat("===================================================\n\n")




############################################
# SECTION 2.5 — VARIABLE IMPORTANCE + SHAP
# REQUIRES: final_rf, final_xgb, final_brt,
#   predictor_cols, feature_labels,
#   dir_figures, dir_tables, dir_models,
#   X_matrix, .log
#
# REVISED:
#   1. Ensemble importance = UNWEIGHTED mean
#      across RF/XGBoost/BRT (softmax removed).
#   2. SHAP beeswarm + mean|SHAP| bar computed
#      from the ENSEMBLE (RF+XGBoost+BRT), also
#      unweighted, via fastshap on probability
#      scale — replaces XGBoost-only predcontrib.
#   3. Plot labels come from feature_labels
#      (edit that vector in section_0 to control
#      full descriptive names on ALL figures).
############################################

cat("===================================================\n")
cat("SECTION 2.5 — VARIABLE IMPORTANCE + SHAP\n")
cat("===================================================\n\n")

required_objects <- c("final_rf","final_xgb","predictor_cols",
                      "feature_labels","X_matrix",
                      "dir_figures","dir_tables","dir_models",".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

#install.packages(c("ggbeeswarm", "patchwork", "fastshap"))
library(ggplot2)
library(ggbeeswarm)
library(patchwork)
library(dplyr)
library(fastshap)

imp_list <- list()

# ── RF importance ─────────────────────────────────────────────────────────────
if (!is.null(final_rf)) {
  rf_imp <- randomForest::importance(final_rf)[, "MeanDecreaseGini"]
  rf_imp <- rf_imp / max(rf_imp, na.rm = TRUE) * 100
  imp_list[["RF"]] <- data.frame(
    variable   = names(rf_imp),
    importance = as.numeric(rf_imp),
    model      = "RF",
    stringsAsFactors = FALSE)
  cat(sprintf("RF: %d variables\n", length(rf_imp)))
}

# ── XGBoost importance ────────────────────────────────────────────────────────
if (!is.null(final_xgb)) {
  xgb_imp <- xgboost::xgb.importance(model = final_xgb)
  xgb_imp$Gain_norm <- xgb_imp$Gain / max(xgb_imp$Gain, na.rm = TRUE) * 100
  imp_list[["XGBoost"]] <- data.frame(
    variable   = xgb_imp$Feature,
    importance = xgb_imp$Gain_norm,
    model      = "XGBoost",
    stringsAsFactors = FALSE)
  cat(sprintf("XGBoost: %d variables\n", nrow(xgb_imp)))
}

# ── BRT importance ────────────────────────────────────────────────────────────
if (exists("final_brt") && !is.null(final_brt)) {
  brt_sum <- summary(final_brt, plotit = FALSE)
  brt_imp <- brt_sum$rel.inf / max(brt_sum$rel.inf, na.rm = TRUE) * 100
  imp_list[["BRT"]] <- data.frame(
    variable   = brt_sum$var,
    importance = as.numeric(brt_imp),
    model      = "BRT",
    stringsAsFactors = FALSE)
  cat(sprintf("BRT: %d variables\n", nrow(brt_sum)))
}

if (length(imp_list) == 0L) stop("No importance data available.")

# ── Ensemble importance (UNWEIGHTED mean across models) ───────────────────────
# Simple average of per-model normalised importance for each variable,
# using whichever models actually contain that variable. No softmax.
all_vars    <- unique(unlist(lapply(imp_list, `[[`, "variable")))
model_names <- names(imp_list)   # RF, XGBoost, BRT (Ensemble not yet added)

ens_imp <- sapply(all_vars, function(v) {
  vals <- sapply(model_names, function(mn) {
    row <- imp_list[[mn]][imp_list[[mn]]$variable == v, ]
    if (nrow(row) == 0L) NA_real_ else row$importance[1L]
  })
  mean(vals, na.rm = TRUE)
})

imp_list[["Ensemble"]] <- data.frame(
  variable   = names(ens_imp),
  importance = as.numeric(ens_imp),
  model      = "Ensemble",
  stringsAsFactors = FALSE)

# ── Combine and save ──────────────────────────────────────────────────────────
imp_all <- do.call(rbind, imp_list)
imp_all$label <- as.character(feature_labels[imp_all$variable])
imp_all$label[is.na(imp_all$label)] <- imp_all$variable[is.na(imp_all$label)]

write.csv(imp_all,
          file.path(dir_tables, "importance_rankings.csv"),
          row.names = FALSE)
cat("\nImportance rankings saved (unweighted ensemble).\n\n")

# ── Ensemble ranking ──────────────────────────────────────────────────────────
ens_ranked <- imp_list[["Ensemble"]]
ens_ranked <- ens_ranked[order(-ens_ranked$importance), ]
ens_ranked$rank  <- seq_len(nrow(ens_ranked))
ens_ranked$label <- as.character(feature_labels[ens_ranked$variable])
ens_ranked$label[is.na(ens_ranked$label)] <-
  ens_ranked$variable[is.na(ens_ranked$label)]

cat("Top 10 ensemble (unweighted) variables:\n")
print(head(ens_ranked[, c("rank","variable","importance")], 10))
cat("\n")

# ══════════════════════════════════════════════════════
# SHAP VALUES — ENSEMBLE (RF + XGBoost + BRT), UNWEIGHTED
# All three models explained on the SAME 0-1 probability
# scale via fastshap, then averaged with equal weights so
# the beeswarm matches the deployed (unweighted) ensemble.
# ══════════════════════════════════════════════════════

cat("Computing ENSEMBLE SHAP values (unweighted RF + XGBoost + BRT)...\n")

set.seed(12345)
NSIM  <- 100   # Monte-Carlo replicates; raise for stability, lower for speed
X_df  <- as.data.frame(X_matrix)[, predictor_cols, drop = FALSE]

has_brt <- exists("final_brt") && !is.null(final_brt)

# ── Probability-scale prediction wrappers (match Section 2.4 signatures) ──────
pfun_rf  <- function(object, newdata)                     # presence class = "1"
  as.numeric(predict(object, newdata, type = "prob")[, "1"])

pfun_xgb <- function(object, newdata)                     # binary:logistic -> prob
  as.numeric(predict(object, xgboost::xgb.DMatrix(data = as.matrix(newdata))))

if (has_brt) {
  brt_ntrees <- final_brt$gbm.call$best.trees
  pfun_brt   <- function(object, newdata)
    as.numeric(predict(object, as.data.frame(newdata),
                       n.trees = brt_ntrees, type = "response"))
}

shap_df     <- NULL
shap_matrix <- NULL

tryCatch({
  
  shap_mats <- list()
  
  shap_mats[["RF"]] <- as.matrix(fastshap::explain(
    final_rf, X = X_df, pred_wrapper = pfun_rf, nsim = NSIM, adjust = TRUE))
  cat("  RF SHAP done.\n")
  
  shap_mats[["XGBoost"]] <- as.matrix(fastshap::explain(
    final_xgb, X = X_df, pred_wrapper = pfun_xgb, nsim = NSIM, adjust = TRUE))
  cat("  XGBoost SHAP done.\n")
  
  if (has_brt) {
    shap_mats[["BRT"]] <- as.matrix(fastshap::explain(
      final_brt, X = X_df, pred_wrapper = pfun_brt, nsim = NSIM, adjust = TRUE))
    cat("  BRT SHAP done.\n")
  }
  
  # Align columns and average with EQUAL weights (unweighted ensemble)
  vv          <- colnames(X_df)
  shap_mats   <- lapply(shap_mats, function(m) m[, vv, drop = FALSE])
  shap_matrix <- Reduce(`+`, shap_mats) / length(shap_mats)
  
  cat(sprintf("  Ensemble SHAP matrix: %d rows x %d variables (mean of %d models)\n",
              nrow(shap_matrix), ncol(shap_matrix), length(shap_mats)))
  
  # Keep only predictor columns present
  shap_cols   <- intersect(predictor_cols, colnames(shap_matrix))
  shap_matrix <- shap_matrix[, shap_cols, drop = FALSE]
  
  # Build long-format SHAP dataframe:
  # per observation -> SHAP value + original feature value (for colour)
  shap_long <- do.call(rbind, lapply(shap_cols, function(v) {
    data.frame(
      variable    = v,
      shap_value  = shap_matrix[, v],
      feat_value  = as.numeric(X_matrix[, v]),
      stringsAsFactors = FALSE
    )
  }))
  
  # Labels (full descriptive names come from feature_labels — edit in section_0)
  shap_long$label <- as.character(feature_labels[shap_long$variable])
  shap_long$label[is.na(shap_long$label)] <- shap_long$variable[is.na(shap_long$label)]
  
  # Normalise feature value to 0-1 per variable for colour scale
  shap_long <- shap_long %>%
    dplyr::group_by(variable) %>%
    dplyr::mutate(feat_norm = (feat_value - min(feat_value, na.rm = TRUE)) /
                    (max(feat_value, na.rm = TRUE) -
                       min(feat_value, na.rm = TRUE) + 1e-9)) %>%
    dplyr::ungroup()
  
  # Order variables by mean |SHAP| — matches bar chart order
  shap_order <- shap_long %>%
    dplyr::group_by(label) %>%
    dplyr::summarise(mean_abs = mean(abs(shap_value), na.rm = TRUE),
                     .groups = "drop") %>%
    dplyr::arrange(mean_abs)
  
  shap_long$label <- factor(shap_long$label, levels = shap_order$label)
  
  shap_df <- shap_long
  cat("  Ensemble SHAP values computed successfully.\n\n")
  
}, error = function(e) {
  cat(sprintf("  SHAP computation failed: %s\n", e$message))
})

# ══════════════════════════════════════════════════════
# COMBINED PLOT — Beeswarm SHAP (left) + Mean |SHAP| bar (right)
# Both panels now reflect the ENSEMBLE.
# ══════════════════════════════════════════════════════

if (!is.null(shap_df)) {
  
  tryCatch({
    
    # ── Left panel: beeswarm SHAP ─────────────────────────────────────────────
    p_bee <- ggplot(shap_df,
                    aes(x     = shap_value,
                        y     = label,
                        colour = feat_norm)) +
      ggbeeswarm::geom_quasirandom(
        groupOnX  = FALSE,
        size      = 0.8,
        alpha     = 0.6,
        bandwidth = 0.3) +
      geom_vline(xintercept = 0,
                 colour     = "grey30",
                 linewidth  = 0.4) +
      scale_colour_gradient2(
        low      = "#3182BD",   # blue  = low feature value
        mid      = "#BCBDDC",
        high     = "#DE2D26",   # red   = high feature value
        midpoint = 0.5,
        name     = "Feature\nvalue",
        breaks   = c(0, 1),
        labels   = c("Low", "High")) +
      labs(x = "SHAP value (contribution to predicted RVF suitability)",
           y = NULL) +
      theme_minimal(base_size = 12) +
      theme(
        legend.position  = "left",
        legend.key.height = unit(1.5, "cm"),
        panel.grid.major.y = element_line(colour = "grey92"),
        panel.grid.major.x = element_line(colour = "grey92"),
        axis.text.y      = element_text(size = 12),   # <-- feature-label size
        plot.margin      = margin(5, 10, 5, 5))
    
    # ── Right panel: mean |SHAP| bar ──────────────────────────────────────────
    mean_shap <- shap_df %>%
      dplyr::group_by(label) %>%
      dplyr::summarise(mean_abs = mean(abs(shap_value), na.rm = TRUE),
                       .groups = "drop")
    
    mean_shap$label <- factor(mean_shap$label,
                              levels = levels(shap_df$label))
    
    p_bar <- ggplot(mean_shap,
                    aes(x = mean_abs, y = label)) +
      geom_col(fill = "#4292C6", width = 0.6) +
      labs(x = "Mean |SHAP|
           (average contribution to predicted suitability)",
           y = NULL) +
      theme_minimal(base_size = 12) +
      theme(
        axis.text.y        = element_blank(),
        axis.ticks.y       = element_blank(),
        panel.grid.major.y = element_blank(),
        panel.grid.major.x = element_line(colour = "grey92"),
        plot.margin        = margin(5, 5, 5, 2))
    
    # ── Combine with patchwork ────────────────────────────────────────────────
    p_combined <- p_bee + p_bar +
      patchwork::plot_layout(widths = c(2, 1)) +
      patchwork::plot_annotation(
        title    = "",
        subtitle = "",
        theme    = theme(plot.title    = element_text(face = "bold", size = 12),
                         plot.subtitle = element_text(size = 12, colour = "grey40")))
    
    n_vars <- length(unique(shap_df$label))
    fig_h  <- max(6, n_vars * 0.5)
    
    ggplot2::ggsave(
      file.path(dir_figures, "shap_summary_beeswarm.png"),
      p_combined,
      width  = 13,
      height = fig_h,
      dpi    = 300)
    
    cat("Ensemble SHAP beeswarm plot saved.\n")
    
    # Save SHAP values table (ensemble)
    shap_wide <- as.data.frame(shap_matrix)
    shap_wide$obs_id <- seq_len(nrow(shap_wide))
    write.csv(shap_wide,
              file.path(dir_tables, "shap_values_ensemble.csv"),
              row.names = FALSE)
    cat("Ensemble SHAP values table saved.\n")
    
  }, error = function(e)
    cat(sprintf("SHAP plot failed: %s\n", e$message)))
}

# ── Comparison plot (RF / XGBoost / BRT side by side) ─────────────────────────
tryCatch({
  var_order <- ens_ranked$variable
  plot_df   <- imp_all[imp_all$model != "Ensemble", ]
  plot_df$variable <- factor(plot_df$variable, levels = rev(var_order))
  plot_df$model    <- factor(plot_df$model,
                             levels = c("RF","XGBoost","BRT"))
  
  # show full descriptive labels on axis
  lab_map <- setNames(as.character(feature_labels[levels(plot_df$variable)]),
                      levels(plot_df$variable))
  lab_map[is.na(lab_map)] <- levels(plot_df$variable)[is.na(lab_map)]
  
  p3 <- ggplot(plot_df,
               aes(x = variable, y = importance, fill = model)) +
    geom_col(position = "dodge", width = 0.7) +
    coord_flip() +
    scale_x_discrete(labels = lab_map) +
    scale_fill_manual(
      values = c(RF="#2E86C1", XGBoost="#28B463", BRT="#D94801")) +
    labs(title    = "Variable Importance — RF, XGBoost, BRT",
         subtitle = "Normalised to 0-100 within each model",
         x = NULL, y = "Normalised Importance (%)", fill = "Model") +
    theme_minimal(base_size = 10) +
    theme(legend.position  = "bottom",
          plot.title       = element_text(face = "bold"))
  
  n_vars <- length(var_order)
  fig_h  <- max(6, n_vars * 0.3)
  
  ggplot2::ggsave(
    file.path(dir_figures, "variable_importance_comparison.png"),
    p3, width = 10, height = fig_h, dpi = 300)
  cat("Comparison plot saved.\n")
  
}, error = function(e)
  cat(sprintf("Comparison plot failed: %s\n", e$message)))

# ── Ensemble-only bar chart (unweighted) ──────────────────────────────────────
tryCatch({
  ens_plot       <- ens_ranked
  ens_plot$label <- factor(ens_plot$label, levels = rev(ens_plot$label))
  
  p4 <- ggplot(ens_plot, aes(x = label, y = importance)) +
    geom_col(fill = "#756BB1", width = 0.7) +
    coord_flip() +
    labs(title = "Ensemble Variable Importance (Unweighted Mean Across Models)",
         x = NULL, y = "Mean Importance (%)") +
    theme_minimal(base_size = 10) +
    theme(plot.title = element_text(face = "bold"))
  
  ggplot2::ggsave(
    file.path(dir_figures, "variable_importance_ensemble.png"),
    p4, width = 9, height = fig_h, dpi = 300)
  cat("Ensemble plot saved.\n")
  
}, error = function(e)
  cat(sprintf("Ensemble plot failed: %s\n", e$message)))

.log(sprintf("Section 2.5 complete — top var: %s (%.1f%%)",
             ens_ranked$variable[1], ens_ranked$importance[1]))

cat("===================================================\n")
cat("SECTION 2.5 COMPLETE\n")
cat("===================================================\n\n")




############################################
# SECTION 2.5b — SAVE SHAP OUTPUTS (ENSEMBLE)
############################################

cat("===================================================\n")
cat("SECTION 2.5b — SAVING SHAP OUTPUTS (ENSEMBLE)\n")
cat("===================================================\n\n")

# ── Check SHAP data exists ────────────────────────────────────────────────────
if (!exists("shap_df") || is.null(shap_df)) {
  stop("shap_df not found — ensure Section 2.5 ran successfully.")
}
if (!exists("shap_matrix") || is.null(shap_matrix)) {
  stop("shap_matrix not found — ensure Section 2.5 ran successfully.")
}

library(ggplot2)
library(ggbeeswarm)
library(patchwork)
library(dplyr)

# ── 1. Save SHAP values wide table (ensemble) ────────────────────────────────
shap_wide        <- as.data.frame(shap_matrix)
shap_wide$obs_id <- seq_len(nrow(shap_wide))

write.csv(shap_wide,
          file.path(dir_tables, "shap_values_ensemble.csv"),
          row.names = FALSE)
cat(sprintf("  SHAP wide table saved: %d rows x %d cols\n",
            nrow(shap_wide), ncol(shap_wide)))

# ── 2. Save mean |SHAP| summary table ────────────────────────────────────────
mean_shap_table <- shap_df %>%
  dplyr::group_by(variable, label) %>%
  dplyr::summarise(
    mean_abs_shap = mean(abs(shap_value), na.rm = TRUE),
    sd_abs_shap   = sd(abs(shap_value),   na.rm = TRUE),
    mean_shap     = mean(shap_value,       na.rm = TRUE),
    .groups = "drop"
  ) %>%
  dplyr::arrange(dplyr::desc(mean_abs_shap))

write.csv(mean_shap_table,
          file.path(dir_tables, "shap_mean_summary.csv"),
          row.names = FALSE)
cat(sprintf("  SHAP mean summary saved: %d variables\n",
            nrow(mean_shap_table)))

# ── 3. Rebuild variable order ─────────────────────────────────────────────────
shap_order     <- mean_shap_table %>% dplyr::arrange(mean_abs_shap)
shap_df$label  <- factor(shap_df$label, levels = shap_order$label)
n_vars         <- length(unique(shap_df$label))
fig_h          <- max(6, n_vars * 0.5)

cat(sprintf("\n  Building plot: %d variables, figure height %.1f in\n",
            n_vars, fig_h))

# ── 4. Left panel — beeswarm ──────────────────────────────────────────────────
p_bee <- ggplot2::ggplot(
  shap_df,
  ggplot2::aes(x      = shap_value,
               y      = label,
               colour = feat_norm)) +
  ggbeeswarm::geom_quasirandom(
    groupOnX  = FALSE,
    size      = 0.8,
    alpha     = 0.6,
    bandwidth = 0.3) +
  ggplot2::geom_vline(
    xintercept = 0,
    colour     = "grey30",
    linewidth  = 0.4) +
  ggplot2::scale_colour_gradient2(
    low      = "#3182BD",
    mid      = "#BCBDDC",
    high     = "#DE2D26",
    midpoint = 0.5,
    name     = "Feature\nvalue",
    breaks   = c(0, 1),
    labels   = c("Low", "High")) +
  ggplot2::labs(
    x = "SHAP value (contribution to predicted RVF suitability)",
    y = NULL) +
  ggplot2::theme_minimal(base_size = 12) +
  ggplot2::theme(
    legend.position    = "left",
    legend.key.height  = ggplot2::unit(1.5, "cm"),
    panel.grid.major.y = ggplot2::element_line(colour = "grey92"),
    panel.grid.major.x = ggplot2::element_line(colour = "grey92"),
    axis.text.y        = ggplot2::element_text(size = 12),  # <-- feature-label size
    plot.margin        = ggplot2::margin(5, 10, 5, 5))

# ── 5. Right panel — mean |SHAP| bar ─────────────────────────────────────────
mean_shap_plot <- mean_shap_table %>%
  dplyr::mutate(label = factor(label, levels = shap_order$label))

p_bar <- ggplot2::ggplot(
  mean_shap_plot,
  ggplot2::aes(x = mean_abs_shap, y = label)) +
  ggplot2::geom_col(fill = "#4292C6", width = 0.6) +
  ggplot2::labs(
    x = "Mean |SHAP|
    (Mean contribution to predicted suitability)",
    y = NULL) +
  ggplot2::theme_minimal(base_size = 12) +
  ggplot2::theme(
    axis.text.y        = ggplot2::element_blank(),
    axis.ticks.y       = ggplot2::element_blank(),
    panel.grid.major.y = ggplot2::element_blank(),
    panel.grid.major.x = ggplot2::element_line(colour = "grey92"),
    plot.margin        = ggplot2::margin(5, 5, 5, 2))

# ── 6. Combine panels ─────────────────────────────────────────────────────────
p_combined <- p_bee + p_bar +
  patchwork::plot_layout(widths = c(2, 1)) +
  patchwork::plot_annotation(
    title    = "",
    subtitle = "",
    theme    = ggplot2::theme(
      plot.title    = ggplot2::element_text(face = "bold", size = 12),
      plot.subtitle = ggplot2::element_text(size = 9, colour = "grey40")))

# ── 7. Save plot ──────────────────────────────────────────────────────────────
out_path <- file.path(dir_figures, "shap_summary_beeswarm.png")

ggplot2::ggsave(
  out_path,
  p_combined,
  width  = 13,
  height = fig_h,
  dpi    = 300)

cat(sprintf("  Ensemble beeswarm plot saved: %s\n", out_path))

# ── 8. Confirm all outputs ────────────────────────────────────────────────────
cat("\n--- Saved outputs ---\n")
cat(sprintf("  %s/shap_values_ensemble.csv\n", dir_tables))
cat(sprintf("  %s/shap_mean_summary.csv\n",    dir_tables))
cat(sprintf("  %s/shap_summary_beeswarm.png\n",dir_figures))

cat("\n===================================================\n")
cat("SECTION 2.5b COMPLETE\n")
cat("Proceed to section_2_6_model_evaluation.R\n")
cat("===================================================\n\n")







############################################
# SECTION 2.6 — MODEL EVALUATION
#
# Computes the full performance panel from the
# out-of-fold (OOF) predictions already produced
# in Section 2.4 — NO retraining, so reported
# metrics match the exact predictions that built
# the softmax ensemble weights.
#
# Per-fold metrics use a Youden-optimal (max-TSS)
# threshold selected within each fold (standard
# SDM practice). Aggregated as mean +/- SD across
# folds, plus a pooled-OOF version with a single
# optimal threshold.
#
# Metrics:
#   AUC (+ DeLong 95% CI), Brier, continuous Boyce,
#   sensitivity, specificity, TSS, precision (PPV),
#   NPV, accuracy, F1, Cohen's kappa
#
# REQUIRES (from 2.1b / 2.4):
#   oof_df, cv_folds, N_CV_FOLDS, y_numeric,
#   dir_models, .log
# OPTIONAL:
#   folds, dir_validation
# PRODUCES:
#   validation_fold_metrics.csv   (long, per fold x model)
#   validation_summary.csv        (mean & SD per model)
#   validation_pooled_metrics.csv (pooled OOF per model)
#   validation_metric_comparison.png
############################################

cat("===================================================\n")
cat("SECTION 2.6 — MODEL EVALUATION\n")
cat("===================================================\n\n")

required_objects <- c("oof_df", "cv_folds", "N_CV_FOLDS",
                      "y_numeric", "dir_models", ".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

# Output directory
dir_val <- if (exists("dir_validation")) dir_validation else dir_models
if (!dir.exists(dir_val)) dir.create(dir_val, recursive = TRUE)

# Model columns to evaluate (skip y_true)
model_cols <- setdiff(names(oof_df), "y_true")
cat("Evaluating columns:", paste(model_cols, collapse = ", "), "\n\n")


# ── Continuous Boyce index (Hirzel et al. 2006) ───────────────────────────────
# fit = predictions over the full evaluation set (presences + background);
# obs = predictions at presence locations only.
boyce_continuous <- function(fit, obs, window.w = "default",
                             res = 100L, method = "spearman") {
  fit <- fit[is.finite(fit)]
  obs <- obs[is.finite(obs)]
  if (length(obs) < 10L || length(fit) < 20L) return(NA_real_)
  mini <- min(fit); maxi <- max(fit)
  if (maxi <= mini) return(NA_real_)
  if (identical(window.w, "default")) window.w <- (maxi - mini) / 10
  vec.mov  <- seq(from = mini, to = maxi - window.w, length.out = res)
  interval <- cbind(vec.mov, vec.mov + window.w)
  f <- apply(interval, 1L, function(rng) {
    pi <- sum(obs >= rng[1] & obs <= rng[2]) / length(obs)
    ei <- sum(fit >= rng[1] & fit <= rng[2]) / length(fit)
    if (ei == 0) NA_real_ else pi / ei
  })
  mids <- rowMeans(interval)
  keep <- is.finite(f)
  if (sum(keep) < 3L) return(NA_real_)
  as.numeric(suppressWarnings(cor(f[keep], mids[keep], method = method)))
}


# ── Full metric panel for one prediction vector ───────────────────────────────
# threshold = NULL -> Youden-optimal (max-TSS) cut chosen from the ROC.
calc_metrics <- function(obs, prob, threshold = NULL, compute_boyce = TRUE) {
  obs  <- as.numeric(obs)
  ok   <- is.finite(prob) & is.finite(obs)
  obs  <- obs[ok]; prob <- prob[ok]
  
  out <- data.frame(
    n = length(obs), n_pres = sum(obs == 1), n_abs = sum(obs == 0),
    threshold = NA_real_, auc = NA_real_, auc_lo = NA_real_, auc_hi = NA_real_,
    sensitivity = NA_real_, specificity = NA_real_, tss = NA_real_,
    precision = NA_real_, npv = NA_real_, accuracy = NA_real_,
    f1 = NA_real_, kappa = NA_real_, brier = NA_real_, boyce = NA_real_,
    stringsAsFactors = FALSE)
  
  if (length(unique(obs)) < 2L || length(obs) < 10L) return(out)
  
  # AUC + DeLong 95% CI (fix direction: higher prob => presence)
  roc_obj <- tryCatch(
    pROC::roc(obs, prob, levels = c(0, 1), direction = "<", quiet = TRUE),
    error = function(e) NULL)
  
  if (!is.null(roc_obj)) {
    out$auc <- as.numeric(pROC::auc(roc_obj))
    ci <- tryCatch(as.numeric(pROC::ci.auc(roc_obj)),
                   error = function(e) c(NA_real_, NA_real_, NA_real_))
    out$auc_lo <- ci[1]; out$auc_hi <- ci[3]
    
    if (is.null(threshold)) {
      co <- tryCatch(
        pROC::coords(roc_obj, "best", best.method = "youden",
                     ret = "threshold", transpose = FALSE),
        error = function(e) NULL)
      threshold <- if (!is.null(co) && nrow(co) > 0L)
        stats::median(co$threshold, na.rm = TRUE) else 0.5
    }
  } else if (is.null(threshold)) {
    threshold <- 0.5
  }
  if (!is.finite(threshold)) threshold <- 0.5
  out$threshold <- threshold
  
  # Confusion matrix at threshold
  cls <- as.integer(prob >= threshold)
  tp <- sum(cls == 1 & obs == 1); fp <- sum(cls == 1 & obs == 0)
  fn <- sum(cls == 0 & obs == 1); tn <- sum(cls == 0 & obs == 0)
  N  <- tp + fp + fn + tn
  
  sens <- if ((tp + fn) > 0) tp / (tp + fn) else NA_real_
  spec <- if ((tn + fp) > 0) tn / (tn + fp) else NA_real_
  prec <- if ((tp + fp) > 0) tp / (tp + fp) else NA_real_
  npv  <- if ((tn + fn) > 0) tn / (tn + fn) else NA_real_
  acc  <- if (N > 0) (tp + tn) / N else NA_real_
  f1   <- if (!is.na(prec) && !is.na(sens) && (prec + sens) > 0)
    2 * prec * sens / (prec + sens) else NA_real_
  tss  <- if (!is.na(sens) && !is.na(spec)) sens + spec - 1 else NA_real_
  
  # Cohen's kappa
  pe <- if (N > 0)
    (((tp + fp) * (tp + fn)) + ((fn + tn) * (fp + tn))) / (N^2) else NA_real_
  kappa <- if (!is.na(acc) && !is.na(pe) && (1 - pe) > 0)
    (acc - pe) / (1 - pe) else NA_real_
  
  out$sensitivity <- sens; out$specificity <- spec; out$tss <- tss
  out$precision   <- prec; out$npv <- npv;          out$accuracy <- acc
  out$f1 <- f1;            out$kappa <- kappa
  out$brier <- mean((prob - obs)^2)
  
  if (compute_boyce)
    out$boyce <- tryCatch(boyce_continuous(fit = prob, obs = prob[obs == 1]),
                          error = function(e) NA_real_)
  out
}


# ── Per-fold metrics ──────────────────────────────────────────────────────────
cat("Computing per-fold metrics (Youden-optimal threshold per fold)...\n")
y_true <- oof_df$y_true
fold_metrics <- list()

for (f in seq_len(N_CV_FOLDS)) {
  te <- cv_folds[[f]]
  if (length(te) < 5L) { cat(sprintf("  Fold %d skipped (too few rows)\n", f)); next }
  for (mc in model_cols) {
    m <- calc_metrics(obs = y_true[te], prob = oof_df[[mc]][te])
    m <- cbind(fold = f, model = mc, m, stringsAsFactors = FALSE)
    fold_metrics[[length(fold_metrics) + 1L]] <- m
  }
}

fold_metrics_df <- do.call(rbind, fold_metrics)
rownames(fold_metrics_df) <- NULL
write.csv(fold_metrics_df,
          file.path(dir_val, "validation_fold_metrics.csv"),
          row.names = FALSE)
cat(sprintf("Saved fold-level metrics (%d rows)\n\n", nrow(fold_metrics_df)))


# ── Aggregate: mean +/- SD across folds ───────────────────────────────────────
metric_names <- c("auc", "sensitivity", "specificity", "tss",
                  "precision", "npv", "accuracy", "f1",
                  "kappa", "brier", "boyce", "threshold")

agg_list <- lapply(model_cols, function(mc) {
  sub <- fold_metrics_df[fold_metrics_df$model == mc, , drop = FALSE]
  row <- data.frame(model = mc, n_folds = nrow(sub), stringsAsFactors = FALSE)
  for (nm in metric_names) {
    row[[paste0(nm, "_mean")]] <- mean(sub[[nm]], na.rm = TRUE)
    row[[paste0(nm, "_sd")]]   <- stats::sd(sub[[nm]], na.rm = TRUE)
  }
  row
})
summary_df <- do.call(rbind, agg_list)
rownames(summary_df) <- NULL
write.csv(summary_df,
          file.path(dir_val, "validation_summary.csv"),
          row.names = FALSE)

cat("Cross-validated performance (mean +/- SD across folds):\n\n")
for (i in seq_len(nrow(summary_df))) {
  cat(sprintf("  %-20s AUC=%.4f(%.4f) TSS=%.4f Sens=%.4f Spec=%.4f F1=%.4f\n",
              summary_df$model[i],
              summary_df$auc_mean[i],  summary_df$auc_sd[i],
              summary_df$tss_mean[i],
              summary_df$sensitivity_mean[i],
              summary_df$specificity_mean[i],
              summary_df$f1_mean[i]))
}
cat("\n")


# ── Pooled-OOF metrics (single Youden-optimal threshold) ──────────────────────
cat("Computing pooled-OOF metrics...\n")
pooled_list <- lapply(model_cols, function(mc) {
  m <- calc_metrics(obs = y_true, prob = oof_df[[mc]])
  cbind(model = mc, m, stringsAsFactors = FALSE)
})
pooled_df <- do.call(rbind, pooled_list)
rownames(pooled_df) <- NULL
write.csv(pooled_df,
          file.path(dir_val, "validation_pooled_metrics.csv"),
          row.names = FALSE)
cat(sprintf("Saved pooled metrics (%d models)\n\n", nrow(pooled_df)))


# ── Multi-metric comparison plot (mean +/- SD) ────────────────────────────────
tryCatch({
  plot_metrics <- c("auc", "tss", "sensitivity", "specificity", "f1")
  mods <- summary_df$model
  M  <- t(as.matrix(summary_df[, paste0(plot_metrics, "_mean")]))
  SD <- t(as.matrix(summary_df[, paste0(plot_metrics, "_sd")]))
  colnames(M) <- mods; rownames(M) <- plot_metrics
  
  png(file.path(dir_val, "validation_metric_comparison.png"),
      width = 11, height = 6, units = "in", res = 300)
  cols <- c("#2E86C1", "#28B463", "#D94801", "#8E44AD", "#E74C3C")
  bp <- barplot(M, beside = TRUE, ylim = c(0, 1.05),
                col = cols[seq_len(nrow(M))],
                legend.text = plot_metrics,
                args.legend = list(x = "topright", bty = "n", ncol = 1),
                main = "Cross-validated performance by model",
                ylab = "Metric value", las = 1)
  arrows(bp, M - SD, bp, M + SD, angle = 90, code = 3,
         length = 0.03, col = "grey30", lwd = 0.8)
  dev.off()
  cat("Saved validation_metric_comparison.png\n\n")
}, error = function(e) {
  if (dev.cur() > 1L) dev.off()
  cat(sprintf("Plot skipped: %s\n\n", e$message))
})


.log(sprintf("Section 2.6 complete — ensemble_weighted CV AUC: %.4f",
             summary_df$auc_mean[summary_df$model == "ensemble_weighted"][1]))

cat("===================================================\n")
cat("SECTION 2.6 COMPLETE — MODEL EVALUATION\n")
cat("===================================================\n\n")
cat("Outputs in:", dir_val, "\n")
cat("Proceed to section_2_7_temporal_transferability.R\n\n")









############################################
# SECTION 2.8 — PARTIAL DEPENDENCE & ICE
# Manual computation — no pdp::partial()
# REQUIRES: final_rf, final_xgb, final_brt,
#   X_matrix, predictor_cols, feature_labels,
#   dir_figures, dir_tables, .log
############################################

cat("===================================================\n")
cat("SECTION 2.8 — PDP AND ICE PLOTS\n")
cat("===================================================\n\n")

required_objects <- c("X_matrix","predictor_cols","feature_labels",
                      "dir_figures",".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

# ── Sub-directories ───────────────────────────────────────────────────────────
pdp_dir      <- file.path(dir_figures, "pdp_ice")
pdp_solo_dir <- file.path(pdp_dir, "individual_pdp")
ice_solo_dir <- file.path(pdp_dir, "individual_ice")
for (d in c(pdp_dir, pdp_solo_dir, ice_solo_dir))
  if (!dir.exists(d)) dir.create(d, recursive = TRUE)

cat(sprintf("Output dirs confirmed:\n  %s\n  %s\n  %s\n\n",
            pdp_dir, pdp_solo_dir, ice_solo_dir))

# ── Data setup ────────────────────────────────────────────────────────────────
set.seed(GLOBAL_SEED)
X_df <- as.data.frame(X_matrix)

# ICE sample — 60 rows is plenty for clear curves
n_ice   <- min(60L, nrow(X_df))
ice_idx <- sample(nrow(X_df), n_ice)
X_ice   <- X_df[ice_idx, , drop = FALSE]

# Grid resolution for x-axis sweep
N_GRID <- 25L

# ── Variable list ─────────────────────────────────────────────────────────────
imp_file <- file.path(dir_tables, "importance_rankings.csv")
if (file.exists(imp_file)) {
  imp_tbl <- read.csv(imp_file, stringsAsFactors = FALSE)
  # Strip model-name suffixes written incorrectly (e.g. "slope_deg.RF" -> "slope_deg")
  imp_tbl$variable <- sub("\\.(RF|XGBoost|BRT|Ensemble)$", "", imp_tbl$variable)
  cat(sprintf("importance_rankings.csv: %d rows, models: %s\n",
              nrow(imp_tbl), paste(unique(imp_tbl$model), collapse=", ")))
  ens_imp  <- imp_tbl[imp_tbl$model == "Ensemble", ]
  ens_imp  <- ens_imp[order(-ens_imp$importance), ]
  top_vars <- intersect(ens_imp$variable, predictor_cols)
  cat(sprintf("Ensemble rows: %d | overlap with predictor_cols: %d\n",
              nrow(ens_imp), length(top_vars)))
  if (length(top_vars) == 0L)
    cat("WARNING: still 0 overlap after suffix strip — check variable names\n")
} else {
  top_vars <- character(0)
  cat("importance_rankings.csv NOT found.\n")
}

# Fallback 1: use predictor_cols directly
if (length(top_vars) == 0L && length(predictor_cols) > 0L) {
  top_vars <- predictor_cols
  cat(sprintf("Fallback 1: using predictor_cols (%d vars)\n", length(top_vars)))
}
# Fallback 2: use colnames of X_matrix
if (length(top_vars) == 0L) {
  top_vars <- colnames(X_matrix)
  cat(sprintf("Fallback 2: using colnames(X_matrix) (%d vars)\n", length(top_vars)))
}
if (length(top_vars) == 0L)
  stop("top_vars is empty — cannot proceed.")

grid_vars <- head(top_vars, 12L)
cat(sprintf("Standalone plots : all %d variables\n", length(top_vars)))
cat(sprintf("Grid panels      : top %d variables\n\n", length(grid_vars)))

# ── Unified prediction function ───────────────────────────────────────────────
# Takes a named list entry from `mods`, returns numeric vector of P(presence)
.predict_prob <- function(mod_entry, newdata_df) {
  mn  <- mod_entry$name
  m   <- mod_entry$m
  nd  <- as.data.frame(newdata_df)
  tryCatch({
    if (mn == "RF") {
      as.numeric(predict(m, nd, type = "prob")[, "1"])
    } else if (mn == "XGBoost") {
      as.numeric(predict(m, xgboost::xgb.DMatrix(
        data = as.matrix(nd[, predictor_cols, drop = FALSE]))))
    } else if (mn == "BRT") {
      as.numeric(predict(m, newdata = nd,
                         n.trees = m$gbm.call$best.trees,
                         type    = "response"))
    } else {
      stop(sprintf("Unknown model name: %s", mn))
    }
  }, error = function(e) {
    cat(sprintf("      predict() failed [%s]: %s\n", mn, e$message))
    rep(NA_real_, nrow(nd))
  })
}

# ── Model list ────────────────────────────────────────────────────────────────
mods <- list()
if (exists("final_rf")  && !is.null(final_rf))
  mods[["RF"]]      <- list(name = "RF",      m = final_rf)
if (exists("final_xgb") && !is.null(final_xgb))
  mods[["XGBoost"]] <- list(name = "XGBoost", m = final_xgb)
if (exists("final_brt") && !is.null(final_brt))
  mods[["BRT"]]     <- list(name = "BRT",     m = final_brt)

if (length(mods) == 0L) stop("No models available.")
cat(sprintf("Models: %s\n\n", paste(names(mods), collapse = ", ")))

mod_cols <- c(RF = "#2E86C1", XGBoost = "#28B463", BRT = "#D94801")

# ════════════════════════════════════════════════════════════════════════════
# PRE-FLIGHT DIAGNOSTICS
# Runs a single prediction for each model on 5 rows and prints raw output.
# If these fail or return NA, PDPs/ICE will also fail — fix models first.
# ════════════════════════════════════════════════════════════════════════════
cat("=== PRE-FLIGHT: X_matrix inspection ===\n")
cat(sprintf("  X_matrix dim         : %d rows x %d cols\n", nrow(X_matrix), ncol(X_matrix)))
cat(sprintf("  predictor_cols count : %d\n", length(predictor_cols)))

# Check column alignment
missing_cols <- setdiff(predictor_cols, colnames(X_matrix))
extra_cols   <- setdiff(colnames(X_matrix), predictor_cols)
cat(sprintf("  predictor_cols missing from X_matrix : %d  %s\n",
            length(missing_cols),
            if (length(missing_cols) > 0) paste(missing_cols, collapse=", ") else "(none)"))
cat(sprintf("  X_matrix cols not in predictor_cols  : %d  %s\n",
            length(extra_cols),
            if (length(extra_cols) > 0) paste(extra_cols, collapse=", ") else "(none)"))

# NA summary per column
na_counts <- colSums(is.na(X_matrix))
bad_cols  <- names(na_counts[na_counts == nrow(X_matrix)])
cat(sprintf("  All-NA columns       : %d  %s\n",
            length(bad_cols),
            if (length(bad_cols) > 0) paste(bad_cols, collapse=", ") else "(none)"))

# Variance check
zero_var <- names(which(apply(X_matrix, 2, function(x) var(x, na.rm=TRUE) == 0 || is.na(var(x, na.rm=TRUE)))))
cat(sprintf("  Zero-variance cols   : %d  %s\n",
            length(zero_var),
            if (length(zero_var) > 0) paste(zero_var, collapse=", ") else "(none)"))

cat("\n=== PRE-FLIGHT: Live prediction test (5 rows) ===\n")
test_df  <- X_df[1:min(5, nrow(X_df)), , drop = FALSE]
for (mn in names(mods)) {
  preds <- .predict_prob(mods[[mn]], test_df)
  cat(sprintf("  [%s] raw predictions : %s\n", mn,
              paste(round(preds, 4), collapse = ", ")))
  cat(sprintf("           NA count   : %d / %d\n",
              sum(is.na(preds)), length(preds)))
  cat(sprintf("           range      : [%.4f, %.4f]\n",
              min(preds, na.rm=TRUE), max(preds, na.rm=TRUE)))
}
cat("\n")

# ── Manual PDP computation ────────────────────────────────────────────────────
# For each grid value of the focal variable, replace that column in the full
# training set, predict for all rows, then average → marginal effect.
.compute_pdp <- function(mod_entry, focal_var, train_df, n_grid = N_GRID) {
  x_vals <- seq(min(train_df[[focal_var]], na.rm = TRUE),
                max(train_df[[focal_var]], na.rm = TRUE),
                length.out = n_grid)
  yhat <- vapply(x_vals, function(xv) {
    nd <- train_df
    nd[[focal_var]] <- xv
    p  <- .predict_prob(mod_entry, nd)
    mean(p, na.rm = TRUE)
  }, numeric(1L))
  data.frame(x = x_vals, yhat = yhat, model = mod_entry$name,
             stringsAsFactors = FALSE)
}

# ── Manual ICE computation ────────────────────────────────────────────────────
# For each grid value of the focal variable, replace that column for each
# ICE row individually → one curve per row.
.compute_ice <- function(mod_entry, focal_var, ice_df, n_grid = N_GRID) {
  x_vals  <- seq(min(ice_df[[focal_var]], na.rm = TRUE),
                 max(ice_df[[focal_var]], na.rm = TRUE),
                 length.out = n_grid)
  n_rows  <- nrow(ice_df)
  results <- vector("list", n_grid)
  for (gi in seq_along(x_vals)) {
    nd           <- ice_df
    nd[[focal_var]] <- x_vals[gi]
    preds        <- .predict_prob(mod_entry, nd)
    results[[gi]] <- data.frame(
      x       = x_vals[gi],
      yhat    = preds,
      row_id  = seq_len(n_rows),
      model   = mod_entry$name,
      stringsAsFactors = FALSE)
  }
  do.call(rbind, results)
}

# ── Plot-save helper ──────────────────────────────────────────────────────────
.save_gg <- function(p, path, w = 7, h = 4.5) {
  tryCatch({
    ggplot2::ggsave(path, plot = p, width = w, height = h,
                    dpi = 300, bg = "white")
    cat(sprintf("    [OK] %s\n", basename(path)))
    TRUE
  }, error = function(e) {
    cat(sprintf("    [FAIL] %s — %s\n", basename(path), e$message))
    FALSE
  })
}

# ════════════════════════════════════════════════════════════════════════════
# A — PDP PLOTS
# ════════════════════════════════════════════════════════════════════════════
cat("=== A: PDP plots ===\n")
pdp_grid_list <- list()
n_pdp_saved   <- 0L

for (vname in top_vars) {
  lbl_v <- feature_labels[vname]; lbl <- if (!is.na(lbl_v) && nzchar(lbl_v)) lbl_v else vname
  pdp_rows <- list()
  cat(sprintf("  PDP [%s]:", vname))
  
  for (mn in names(mods)) {
    rows <- .compute_pdp(mods[[mn]], vname, X_df)
    if (all(is.na(rows$yhat))) {
      cat(sprintf(" [%s FAIL]", mn))
    } else {
      pdp_rows[[mn]] <- rows
      cat(sprintf(" [%s OK]", mn))
    }
  }
  cat("\n")
  
  if (length(pdp_rows) == 0L) { cat("    skipped — all models failed\n"); next }
  
  pd_all <- do.call(rbind, pdp_rows)
  
  p <- ggplot2::ggplot(pd_all,
                       ggplot2::aes(x = x, y = yhat,
                                    colour = model, group = model)) +
    ggplot2::geom_line(linewidth = 1.1) +
    ggplot2::scale_colour_manual(
      values = mod_cols[intersect(names(mod_cols), pd_all$model)]) +
    ggplot2::labs(
      title    = sprintf("Partial Dependence — %s", lbl),
      subtitle = "Marginal effect on predicted RVF probability",
      x = lbl, y = "Predicted probability", colour = NULL) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      legend.position = "bottom",
      plot.title      = ggplot2::element_text(face = "bold"),
      plot.subtitle   = ggplot2::element_text(colour = "grey45", size = 9))
  
  saved <- .save_gg(p, file.path(pdp_solo_dir, sprintf("pdp_%s.png", vname)))
  if (saved) n_pdp_saved <- n_pdp_saved + 1L
  
  if (vname %in% grid_vars)
    pdp_grid_list[[vname]] <- p +
    ggplot2::labs(title = lbl, subtitle = NULL) +
    ggplot2::theme(plot.title      = ggplot2::element_text(size = 9, face = "bold"),
                   legend.position = "bottom",
                   legend.text     = ggplot2::element_text(size = 7),
                   legend.key.size = ggplot2::unit(0.35, "cm"))
}

cat(sprintf("\nPDP standalone saved: %d / %d\n", n_pdp_saved, length(top_vars)))

if (length(pdp_grid_list) > 0L) {
  tryCatch({
    nc <- min(3L, length(pdp_grid_list))
    nr <- ceiling(length(pdp_grid_list) / nc)
    g  <- gridExtra::arrangeGrob(grobs = pdp_grid_list, ncol = nc)
    ggplot2::ggsave(file.path(pdp_dir, "pdp_grid.png"), plot = g,
                    width = nc * 4, height = nr * 3.5, dpi = 300, bg = "white")
    cat(sprintf("PDP grid saved (%d plots, %d×%d)\n",
                length(pdp_grid_list), nr, nc))
  }, error = function(e) cat(sprintf("PDP grid failed: %s\n", e$message)))
}

# ════════════════════════════════════════════════════════════════════════════
# B — ICE PLOTS
# ════════════════════════════════════════════════════════════════════════════
cat("\n=== B: ICE plots ===\n")
ice_grid_list <- list()
n_ice_saved   <- 0L

for (vname in top_vars) {
  lbl_v <- feature_labels[vname]; lbl <- if (!is.na(lbl_v) && nzchar(lbl_v)) lbl_v else vname
  ice_rows <- list()
  cat(sprintf("  ICE [%s]:", vname))
  
  for (mn in names(mods)) {
    rows <- .compute_ice(mods[[mn]], vname, X_ice)
    if (all(is.na(rows$yhat))) {
      cat(sprintf(" [%s FAIL]", mn))
    } else {
      ice_rows[[mn]] <- rows
      cat(sprintf(" [%s OK]", mn))
    }
  }
  cat("\n")
  
  if (length(ice_rows) == 0L) { cat("    skipped — all models failed\n"); next }
  
  ic_all <- do.call(rbind, ice_rows)
  
  # PDP overlay: mean yhat per x × model
  pd_ov <- aggregate(yhat ~ x + model, data = ic_all, FUN = mean)
  
  p <- ggplot2::ggplot(ic_all,
                       ggplot2::aes(x = x, y = yhat,
                                    group = interaction(row_id, model),
                                    colour = model)) +
    ggplot2::geom_line(alpha = 0.18, linewidth = 0.35) +
    ggplot2::geom_line(data        = pd_ov,
                       ggplot2::aes(x = x, y = yhat,
                                    group = model, colour = model),
                       linewidth   = 1.3,
                       inherit.aes = FALSE) +
    ggplot2::scale_colour_manual(
      values = mod_cols[intersect(names(mod_cols), ic_all$model)]) +
    ggplot2::labs(
      title    = sprintf("ICE — %s", lbl),
      subtitle = sprintf("Thin: %d individual samples · Thick: mean (PDP)", n_ice),
      x = lbl, y = "Predicted probability", colour = NULL) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      legend.position = "bottom",
      plot.title      = ggplot2::element_text(face = "bold"),
      plot.subtitle   = ggplot2::element_text(colour = "grey45", size = 9))
  
  saved <- .save_gg(p, file.path(ice_solo_dir, sprintf("ice_%s.png", vname)))
  if (saved) n_ice_saved <- n_ice_saved + 1L
  
  if (vname %in% grid_vars)
    ice_grid_list[[vname]] <- p +
    ggplot2::labs(title = lbl, subtitle = NULL) +
    ggplot2::theme(plot.title      = ggplot2::element_text(size = 9, face = "bold"),
                   legend.position = "bottom",
                   legend.text     = ggplot2::element_text(size = 7),
                   legend.key.size = ggplot2::unit(0.35, "cm"))
}

cat(sprintf("\nICE standalone saved: %d / %d\n", n_ice_saved, length(top_vars)))

if (length(ice_grid_list) > 0L) {
  tryCatch({
    nc <- min(3L, length(ice_grid_list))
    nr <- ceiling(length(ice_grid_list) / nc)
    g  <- gridExtra::arrangeGrob(grobs = ice_grid_list, ncol = nc)
    ggplot2::ggsave(file.path(pdp_dir, "ice_grid.png"), plot = g,
                    width = nc * 4, height = nr * 3.5, dpi = 300, bg = "white")
    cat(sprintf("ICE grid saved (%d plots, %d×%d)\n",
                length(ice_grid_list), nr, nc))
  }, error = function(e) cat(sprintf("ICE grid failed: %s\n", e$message)))
}

# ── Summary ───────────────────────────────────────────────────────────────────
cat(sprintf("\n── Section 2.8 output summary ──────────────────────────\n"))
cat(sprintf("  individual_pdp/  : %d / %d PDP plots\n", n_pdp_saved, length(top_vars)))
cat(sprintf("  individual_ice/  : %d / %d ICE plots\n", n_ice_saved, length(top_vars)))
cat(sprintf("  pdp_grid.png     : panel of top %d\n", length(pdp_grid_list)))
cat(sprintf("  ice_grid.png     : panel of top %d\n", length(ice_grid_list)))
cat(sprintf("────────────────────────────────────────────────────────\n\n"))

.log(sprintf("Section 2.8 complete — PDP %d/%d, ICE %d/%d",
             n_pdp_saved, length(top_vars), n_ice_saved, length(top_vars)))

cat("===================================================\n")
cat("SECTION 2.8 COMPLETE\n")
cat("Proceed to section_2_9_shap.R\n")
cat("===================================================\n\n")




############################################
# SECTION 2.9 — SHAP ANALYSIS
# REQUIRES: final_rf, final_xgb, final_brt,
#   X_matrix, y_numeric, predictor_cols,
#   feature_labels, softmax_w,
#   dir_figures, dir_tables, .log
############################################

cat("===================================================\n")
cat("SECTION 2.9 — SHAP ANALYSIS\n")
cat("===================================================\n\n")

required_objects <- c("X_matrix","y_numeric","predictor_cols",
                      "feature_labels","softmax_w",
                      "dir_figures","dir_tables",".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Missing:", paste(missing_obj, collapse = ", ")))

# ── Sub-directories ───────────────────────────────────────────────────────────
shap_dir     <- file.path(dir_figures, "shap")
shap_bar_dir <- file.path(shap_dir, "individual_bar")
shap_bee_dir <- file.path(shap_dir, "individual_beeswarm")
shap_dep_dir <- file.path(shap_dir, "individual_dependence")
for (d in c(shap_dir, shap_bar_dir, shap_bee_dir, shap_dep_dir))
  if (!dir.exists(d)) dir.create(d, recursive = TRUE)

cat(sprintf("Output dirs confirmed:\n  %s\n  %s\n  %s\n  %s\n\n",
            shap_dir, shap_bar_dir, shap_bee_dir, shap_dep_dir))

# ── SHAP sample ───────────────────────────────────────────────────────────────
set.seed(GLOBAL_SEED)
n_shap    <- min(300L, nrow(X_matrix))
shap_idx  <- sample(nrow(X_matrix), n_shap)
X_shap    <- X_matrix[shap_idx, , drop = FALSE]
X_shap_df <- as.data.frame(X_shap)
y_shap    <- y_numeric[shap_idx]
cat(sprintf("SHAP sample: %d rows x %d features\n\n", n_shap, ncol(X_shap)))

# ── Prediction wrappers ───────────────────────────────────────────────────────
pw_rf <- function(object, newdata)
  predict(object, as.data.frame(newdata), type = "prob")[, "1"]

pw_xgb <- function(object, newdata)
  predict(object, xgboost::xgb.DMatrix(
    data = as.matrix(as.data.frame(newdata)[, predictor_cols, drop = FALSE])))

pw_brt <- function(object, newdata)
  as.numeric(predict(object, newdata = as.data.frame(newdata),
                     n.trees = object$gbm.call$best.trees,
                     type    = "response"))

# ── Compute SHAP per model ────────────────────────────────────────────────────
shap_results <- list()

if (exists("final_rf") && !is.null(final_rf)) tryCatch({
  cat("Computing RF SHAP...\n")
  sv <- fastshap::explain(final_rf, X = X_shap_df,
                          pred_wrapper = pw_rf, nsim = 30L)
  shap_results[["RF"]] <- as.matrix(sv)
  cat(sprintf("  RF SHAP done: %d x %d\n", nrow(shap_results[["RF"]]),
              ncol(shap_results[["RF"]])))
}, error = function(e) cat(sprintf("  RF SHAP failed: %s\n", e$message)))

if (exists("final_xgb") && !is.null(final_xgb)) tryCatch({
  cat("Computing XGBoost SHAP (native predcontrib)...\n")
  sv <- predict(final_xgb,
                xgboost::xgb.DMatrix(data = X_shap),
                predcontrib = TRUE)
  sv <- sv[, seq_len(ncol(sv) - 1L), drop = FALSE]   # drop BIAS column
  # Align column names to predictor_cols
  if (ncol(sv) == length(predictor_cols)) {
    colnames(sv) <- predictor_cols
  } else {
    colnames(sv) <- predictor_cols[seq_len(ncol(sv))]
  }
  shap_results[["XGBoost"]] <- sv
  cat(sprintf("  XGBoost SHAP done: %d x %d\n", nrow(sv), ncol(sv)))
}, error = function(e) cat(sprintf("  XGBoost SHAP failed: %s\n", e$message)))

if (exists("final_brt") && !is.null(final_brt)) tryCatch({
  cat("Computing BRT SHAP...\n")
  sv <- fastshap::explain(final_brt, X = X_shap_df,
                          pred_wrapper = pw_brt, nsim = 30L)
  shap_results[["BRT"]] <- as.matrix(sv)
  cat(sprintf("  BRT SHAP done: %d x %d\n", nrow(shap_results[["BRT"]]),
              ncol(shap_results[["BRT"]])))
}, error = function(e) cat(sprintf("  BRT SHAP failed: %s\n", e$message)))

if (length(shap_results) == 0L) {
  cat("No SHAP values computed — section skipped.\n")
} else {
  
  cat(sprintf("\nSHAP computed for: %s\n\n", paste(names(shap_results), collapse=", ")))
  
  model_colours <- c(RF = "#2E86C1", XGBoost = "#28B463", BRT = "#D94801",
                     Ensemble = "#756BB1")
  
  # ── Save helper ─────────────────────────────────────────────────────────────
  .save_gg <- function(p, path, w, h) {
    tryCatch({
      ggplot2::ggsave(path, plot = p, width = w, height = h,
                      dpi = 300, bg = "white")
      cat(sprintf("  [OK] %s\n", basename(path)))
      TRUE
    }, error = function(e) {
      cat(sprintf("  [FAIL] %s — %s\n", basename(path), e$message))
      FALSE
    })
  }
  
  # ── Mean |SHAP| importance table ────────────────────────────────────────────
  imp_shap <- do.call(rbind, lapply(names(shap_results), function(mn) {
    sv   <- shap_results[[mn]]
    mabs <- colMeans(abs(sv), na.rm = TRUE)
    data.frame(model = mn, variable = names(mabs),
               mean_abs_shap = as.numeric(mabs),
               stringsAsFactors = FALSE)
  }))
  
  # Softmax-weighted ensemble importance
  all_vars     <- unique(imp_shap$variable)
  ens_shap_imp <- sapply(all_vars, function(v) {
    total_w <- 0; total_i <- 0
    for (mn in names(shap_results)) {
      row <- imp_shap[imp_shap$model == mn & imp_shap$variable == v, ]
      if (nrow(row) == 0L) next
      w       <- if (mn %in% names(softmax_w)) softmax_w[mn] else
        1 / length(shap_results)
      total_i <- total_i + w * row$mean_abs_shap[1L]
      total_w <- total_w + w
    }
    if (total_w == 0) NA_real_ else total_i / total_w
  })
  
  imp_shap <- rbind(imp_shap,
                    data.frame(model = "Ensemble",
                               variable = names(ens_shap_imp),
                               mean_abs_shap = as.numeric(ens_shap_imp),
                               stringsAsFactors = FALSE))
  imp_shap$label <- as.character(feature_labels[imp_shap$variable])
  imp_shap$label[is.na(imp_shap$label)] <- imp_shap$variable[is.na(imp_shap$label)]
  
  write.csv(imp_shap, file.path(dir_tables, "shap_importance.csv"),
            row.names = FALSE)
  cat("SHAP importance table saved.\n\n")
  
  # Ordered ensemble variable list — built ONCE, used everywhere
  ens_imp_df   <- imp_shap[imp_shap$model == "Ensemble", ]
  ens_imp_df   <- ens_imp_df[order(-ens_imp_df$mean_abs_shap), ]
  ens_vars_ord <- ens_imp_df$variable[!is.na(ens_imp_df$mean_abs_shap)]
  
  # Weighted ensemble SHAP matrix
  .make_ens_sv <- function() {
    common  <- Reduce(intersect, lapply(shap_results, colnames))
    mat     <- matrix(0, nrow = nrow(shap_results[[1L]]),
                      ncol = length(common),
                      dimnames = list(NULL, common))
    total_w <- 0
    for (mn in names(shap_results)) {
      w       <- if (mn %in% names(softmax_w)) softmax_w[mn] else
        1 / length(shap_results)
      mat     <- mat + w * shap_results[[mn]][, common, drop = FALSE]
      total_w <- total_w + w
    }
    mat / total_w
  }
  ens_sv <- tryCatch(.make_ens_sv(),
                     error = function(e) { cat(sprintf("Ens SV failed: %s\n", e$message)); NULL })
  
  # All model matrices including ensemble
  all_sv <- shap_results
  if (!is.null(ens_sv)) all_sv[["Ensemble"]] <- ens_sv
  
  # ════════════════════════════════════════════════════════════════════════════
  # A — BAR IMPORTANCE PLOTS
  # ════════════════════════════════════════════════════════════════════════════
  cat("=== A: Bar importance plots ===\n")
  bar_plot_list  <- list()
  n_bar_saved    <- 0L
  
  for (mn in names(all_sv)) {
    df_m <- imp_shap[imp_shap$model == mn, ]
    df_m <- df_m[order(-df_m$mean_abs_shap), ]
    df_m$label <- factor(df_m$label, levels = rev(df_m$label))
    
    p <- ggplot2::ggplot(df_m,
                         ggplot2::aes(x = label, y = mean_abs_shap)) +
      ggplot2::geom_col(fill = model_colours[mn], width = 0.7) +
      ggplot2::coord_flip() +
      ggplot2::labs(
        title    = sprintf("SHAP Feature Importance — %s", mn),
        subtitle = sprintf("Mean |SHAP| · %d sampled predictions", n_shap),
        x = NULL, y = "Mean |SHAP|") +
      ggplot2::theme_minimal(base_size = 11) +
      ggplot2::theme(
        plot.title    = ggplot2::element_text(face = "bold"),
        plot.subtitle = ggplot2::element_text(colour = "grey45", size = 9))
    
    bar_plot_list[[mn]] <- p
    saved <- .save_gg(p,
                      file.path(shap_bar_dir, sprintf("shap_bar_%s.png", mn)),
                      w = 9, h = max(5, nrow(df_m) * 0.30))
    if (saved) n_bar_saved <- n_bar_saved + 1L
  }
  
  # Bar grid panel
  if (length(bar_plot_list) > 1L) {
    tryCatch({
      panel_list <- lapply(names(bar_plot_list), function(mn) {
        bar_plot_list[[mn]] +
          ggplot2::labs(subtitle = NULL) +
          ggplot2::theme(plot.title  = ggplot2::element_text(size = 9, face = "bold"),
                         axis.text.y = ggplot2::element_text(size = 7),
                         axis.text.x = ggplot2::element_text(size = 7))
      })
      nc <- min(2L, length(panel_list))
      nr <- ceiling(length(panel_list) / nc)
      g  <- gridExtra::arrangeGrob(grobs = panel_list, ncol = nc)
      max_rows <- max(sapply(names(all_sv), function(mn)
        nrow(imp_shap[imp_shap$model == mn, ])))
      ggplot2::ggsave(file.path(shap_dir, "shap_bar_grid.png"), plot = g,
                      width  = nc * 7,
                      height = nr * max(5, max_rows * 0.28),
                      dpi = 300, bg = "white")
      cat(sprintf("  Bar grid saved (%d models)\n", length(panel_list)))
    }, error = function(e) cat(sprintf("  Bar grid failed: %s\n", e$message)))
  }
  cat(sprintf("Bar plots saved: %d / %d\n\n", n_bar_saved, length(all_sv)))
  
  # ════════════════════════════════════════════════════════════════════════════
  # B — BEESWARM PLOTS
  # ════════════════════════════════════════════════════════════════════════════
  cat("=== B: Beeswarm plots ===\n")
  bee_plot_list <- list()
  n_bee_saved   <- 0L
  
  for (mn in names(all_sv)) {
    sv_mat   <- all_sv[[mn]]
    # Rank variables by mean|SHAP| for this model
    var_ord  <- names(sort(colMeans(abs(sv_mat), na.rm = TRUE), decreasing = TRUE))
    use_vars <- intersect(var_ord, colnames(X_shap_df))
    
    bdf <- do.call(rbind, lapply(seq_along(use_vars), function(i) {
      v     <- use_vars[i]
      fv    <- X_shap_df[[v]]
      frng  <- diff(range(fv, na.rm = TRUE))
      fnorm <- if (frng > 0) (fv - min(fv, na.rm = TRUE)) / frng else
        rep(0.5, length(fv))
      fnorm[is.na(fnorm)] <- 0.5
      lbl_v <- feature_labels[v]; lbl <- if (!is.na(lbl_v) && nzchar(lbl_v)) lbl_v else v
      data.frame(rank = i, label = lbl, shap_val = sv_mat[, v],
                 feat_norm = fnorm, stringsAsFactors = FALSE)
    }))
    
    lbl_map <- unique(bdf[, c("rank","label")])
    lbl_map <- lbl_map[order(lbl_map$rank), ]
    
    p <- ggplot2::ggplot(bdf,
                         ggplot2::aes(x = shap_val, y = rank,
                                      colour = feat_norm)) +
      ggplot2::geom_jitter(height = 0.25, size = 0.8, alpha = 0.55) +
      ggplot2::scale_colour_gradientn(
        colours = c("#2166AC","#D1E5F0","#FDDBC7","#B2182B"),
        name = "Feature\nvalue", breaks = c(0,1), labels = c("Low","High")) +
      ggplot2::scale_y_continuous(breaks = lbl_map$rank, labels = lbl_map$label) +
      ggplot2::geom_vline(xintercept = 0, colour = "grey30", linewidth = 0.5) +
      ggplot2::labs(
        title    = sprintf("SHAP Beeswarm — %s", mn),
        subtitle = sprintf("%d features · %d samples · colour = normalised feature value",
                           length(use_vars), nrow(sv_mat)),
        x = "SHAP value  (← reduces risk  |  increases risk →)", y = NULL) +
      ggplot2::theme_minimal(base_size = 11) +
      ggplot2::theme(
        plot.title         = ggplot2::element_text(face = "bold"),
        plot.subtitle      = ggplot2::element_text(colour = "grey45", size = 9),
        panel.grid.major.y = ggplot2::element_blank(),
        panel.grid.minor   = ggplot2::element_blank(),
        legend.position    = "right")
    
    bee_plot_list[[mn]] <- p
    saved <- .save_gg(p,
                      file.path(shap_bee_dir,
                                sprintf("shap_beeswarm_%s.png", mn)),
                      w = 10, h = max(6, length(use_vars) * 0.35))
    if (saved) n_bee_saved <- n_bee_saved + 1L
  }
  
  # Beeswarm grid panel (top 12 vars, compact)
  if (length(bee_plot_list) > 0L) {
    tryCatch({
      panel_list <- lapply(names(bee_plot_list), function(mn) {
        sv_mat   <- all_sv[[mn]]
        var_ord  <- names(sort(colMeans(abs(sv_mat), na.rm=TRUE), decreasing=TRUE))
        top12    <- head(intersect(var_ord, colnames(X_shap_df)), 12L)
        sv_top   <- sv_mat[, top12, drop = FALSE]
        bdf2 <- do.call(rbind, lapply(seq_along(top12), function(i) {
          v     <- top12[i]
          fv    <- X_shap_df[[v]]
          frng  <- diff(range(fv, na.rm=TRUE))
          fnorm <- if (frng>0) (fv-min(fv,na.rm=TRUE))/frng else rep(0.5,length(fv))
          fnorm[is.na(fnorm)] <- 0.5
          lbl_v <- feature_labels[v]; lbl <- if (!is.na(lbl_v) && nzchar(lbl_v)) lbl_v else v
          data.frame(rank=i, label=lbl, shap_val=sv_top[,v],
                     feat_norm=fnorm, stringsAsFactors=FALSE)
        }))
        lbl2 <- unique(bdf2[,c("rank","label")]); lbl2 <- lbl2[order(lbl2$rank),]
        ggplot2::ggplot(bdf2,
                        ggplot2::aes(x=shap_val, y=rank, colour=feat_norm)) +
          ggplot2::geom_jitter(height=0.25, size=0.6, alpha=0.5) +
          ggplot2::scale_colour_gradientn(
            colours=c("#2166AC","#D1E5F0","#FDDBC7","#B2182B"),
            name="Feat\nvalue", breaks=c(0,1), labels=c("Lo","Hi")) +
          ggplot2::scale_y_continuous(breaks=lbl2$rank, labels=lbl2$label) +
          ggplot2::geom_vline(xintercept=0, colour="grey30", linewidth=0.4) +
          ggplot2::labs(title=mn, x="SHAP value", y=NULL) +
          ggplot2::theme_minimal(base_size=8) +
          ggplot2::theme(
            plot.title=ggplot2::element_text(face="bold", size=9),
            panel.grid.major.y=ggplot2::element_blank(),
            panel.grid.minor=ggplot2::element_blank(),
            legend.key.size=ggplot2::unit(0.3,"cm"),
            legend.text=ggplot2::element_text(size=7))
      })
      nc <- min(2L, length(panel_list))
      nr <- ceiling(length(panel_list) / nc)
      g  <- gridExtra::arrangeGrob(grobs = panel_list, ncol = nc)
      ggplot2::ggsave(file.path(shap_dir, "shap_beeswarm_grid.png"), plot = g,
                      width = nc * 9, height = nr * 7, dpi = 300, bg = "white")
      cat(sprintf("  Beeswarm grid saved (%d models)\n", length(panel_list)))
    }, error = function(e) cat(sprintf("  Beeswarm grid failed: %s\n", e$message)))
  }
  cat(sprintf("Beeswarm plots saved: %d / %d\n\n", n_bee_saved, length(all_sv)))
  
  # ════════════════════════════════════════════════════════════════════════════
  # C — DEPENDENCE PLOTS  (all variables × all models)
  # ════════════════════════════════════════════════════════════════════════════
  cat("=== C: Dependence plots ===\n")
  n_dep_saved    <- 0L
  dep_grid_plots <- list()   # top-6, first model only, for summary grid
  
  primary_mn <- names(shap_results)[1L]
  
  for (v in ens_vars_ord) {
    lbl_v <- feature_labels[v]; lbl <- if (!is.na(lbl_v) && nzchar(lbl_v)) lbl_v else v
    
    for (mn in names(all_sv)) {
      sv_mat <- all_sv[[mn]]
      if (!v %in% colnames(sv_mat)) next
      if (!v %in% colnames(X_shap_df)) next
      
      dfd <- data.frame(feat_val = X_shap_df[[v]],
                        shap_val = sv_mat[, v])
      
      p <- ggplot2::ggplot(dfd,
                           ggplot2::aes(x = feat_val, y = shap_val)) +
        ggplot2::geom_point(alpha = 0.4, size = 1.2,
                            colour = model_colours[mn]) +
        ggplot2::geom_smooth(method = "loess", se = FALSE,
                             colour = "#E74C3C", linewidth = 0.9,
                             formula = y ~ x) +
        ggplot2::geom_hline(yintercept = 0, linetype = "dashed",
                            colour = "grey50") +
        ggplot2::labs(
          title    = sprintf("SHAP Dependence — %s  [%s]", lbl, mn),
          subtitle = "Points = samples · Red = LOESS trend",
          x = lbl, y = "SHAP value") +
        ggplot2::theme_minimal(base_size = 11) +
        ggplot2::theme(
          plot.title    = ggplot2::element_text(face = "bold"),
          plot.subtitle = ggplot2::element_text(colour = "grey45", size = 9))
      
      saved <- .save_gg(p,
                        file.path(shap_dep_dir,
                                  sprintf("shap_dep_%s_%s.png", v, mn)),
                        w = 6, h = 4)
      if (saved) n_dep_saved <- n_dep_saved + 1L
      
      # Collect top-6 primary model plots for grid
      if (mn == primary_mn && v %in% head(ens_vars_ord, 6L)) {
        dep_grid_plots[[v]] <- p +
          ggplot2::labs(title = sprintf("%s [%s]", lbl, mn), subtitle = NULL) +
          ggplot2::theme(plot.title = ggplot2::element_text(size = 9, face = "bold"))
      }
    }
  }
  
  # Top-6 dependence grid
  if (length(dep_grid_plots) > 0L) {
    tryCatch({
      nc <- min(3L, length(dep_grid_plots))
      nr <- ceiling(length(dep_grid_plots) / nc)
      g  <- gridExtra::arrangeGrob(grobs = dep_grid_plots, ncol = nc)
      ggplot2::ggsave(file.path(shap_dir, "shap_dependence_top6.png"),
                      plot = g, width = nc * 4, height = nr * 3.5,
                      dpi = 300, bg = "white")
      cat(sprintf("  Top-6 dependence grid saved [%s]\n", primary_mn))
    }, error = function(e)
      cat(sprintf("  Dependence grid failed: %s\n", e$message)))
  }
  cat(sprintf("Dependence plots saved: %d\n\n", n_dep_saved))
  
  # ── Save raw SHAP sample values ─────────────────────────────────────────────
  tryCatch({
    sv_save        <- as.data.frame(shap_results[[names(shap_results)[1L]]])
    sv_save$model  <- names(shap_results)[1L]
    sv_save$y_true <- y_shap
    write.csv(sv_save, file.path(dir_tables, "shap_values_sample.csv"),
              row.names = FALSE)
    cat("SHAP sample values CSV saved.\n")
  }, error = function(e) cat(sprintf("SHAP CSV save failed: %s\n", e$message)))
  
  # ── Runtime summary ──────────────────────────────────────────────────────────
  cat(sprintf("\n── Section 2.9 output summary ──────────────────────────\n"))
  cat(sprintf("  shap/individual_bar/         : %d standalone bar plots\n",
              n_bar_saved))
  cat(sprintf("  shap/individual_beeswarm/    : %d standalone beeswarm plots\n",
              n_bee_saved))
  cat(sprintf("  shap/individual_dependence/  : %d dep plots (vars x models)\n",
              n_dep_saved))
  cat(sprintf("  shap/shap_bar_grid.png       : all-model bar panel\n"))
  cat(sprintf("  shap/shap_beeswarm_grid.png  : all-model beeswarm panel\n"))
  cat(sprintf("  shap/shap_dependence_top6.png: top-6 dependence grid\n"))
  cat(sprintf("  tables/shap_importance.csv\n"))
  cat(sprintf("  tables/shap_values_sample.csv\n"))
  cat(sprintf("────────────────────────────────────────────────────────\n\n"))
}

.log(sprintf("Section 2.9 complete — SHAP for %d models", length(shap_results)))

cat("===================================================\n")
cat("SECTION 2.9 COMPLETE\n")
cat("Proceed to section_2_10_national_mapping.R\n")
cat("===================================================\n\n")



#########
#So you need both tmin_c and tmean_c in clim_means as ingredient rasters. 
#Neither enters the model — they are only used to construct the LWI rasters. 
#Run this patch in your session:
#

for (v in c("tmin_c", "tmean_c")) {
  clim_means[[v]] <- vector("list", 12L)
  for (m in 1:12) {
    r <- monthly_weather_cache[[m]]
    if (!is.null(r) && v %in% names(r))
      clim_means[[v]][[m]] <- r[[v]]
  }
  n_ok <- sum(!sapply(clim_means[[v]], is.null))
  cat(sprintf("clim_means[[\"%s\"]] built: %d/12 months\n", v, n_ok))
}
cat("\nclim_means keys now:\n")
print(names(clim_means))





############################################
# SECTION 2.10 — NATIONAL SUITABILITY MAPPING
# REQUIRES: final_rf, final_xgb, final_brt,
#   softmax_w, predictor_cols, topography,
#   monthly_weather_cache, clim_means,
#   mean_lc_raster, ruminant_density,
#   valid_months,
#   dir_maps, dir_tables, dir_figures, .log
#
# EDIT (DLNM retired -> discrete staggered lags):
#   - dlnm_weights_list removed from requirements.
#   - .build_lwi_raster() / .lwi_raw_var() replaced
#     by .build_lag_raster(): for a predictor like
#     "precip_lag1" / "precip_lag2" it returns the driver's
#     climatological raster for the lagged calendar month
#     ((m-1-k) mod 12)+1 (circular wrap), named to match.
#     Model predictors: precip_lag1, precip_lag2, ndvi_lag1,
#     mndwi_lag1, tmin_c_lag1.
#   - Current-month weather raster added to the stack so
#     any raw lag-0 predictor (precip_mm, NDVI, ...) is
#     also available.
#
# NOTE: lag rasters are drawn from clim_means, which must
#   hold precip_mm, NDVI, MNDWI (from ANOMALY_VARS) AND
#   tmin_c (supplied by the clim_means patch). Run that
#   patch before this section.
############################################

cat("===================================================\n")
cat("SECTION 2.10 — NATIONAL SUITABILITY MAPPING\n")
cat("===================================================\n\n")

# -- Required objects ----------------------------------------------------------
required_objects <- c("predictor_cols","topography","monthly_weather_cache",
                      "clim_means","mean_lc_raster","ruminant_density",
                      "valid_months","softmax_w",
                      "dir_maps","dir_tables","dir_figures",".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Section 2.10 — missing objects:", paste(missing_obj, collapse=", ")))

# -- Shared water-body mask + uniform map fonts --------------------------------
# Loaded once (cached in water_vect). .mask_water() sets water-body pixels to NA
# so lakes are blanked on every map AND excluded from any district aggregation
# (full masking). Reused identically across sections 2.10, 2.13, 2.14, KDE.
WATER_SHP <- "C:/personal/personal/QGIS/shapefiles uganda waterbodies/Ug_Waterbodies/Ug_Waterbodies.shp"
if (!exists("water_vect") || is.null(water_vect)) {
  water_vect <- tryCatch(terra::vect(WATER_SHP), error = function(e) NULL)
  if (is.null(water_vect))
    cat("  [WARN] water shapefile not loaded — maps will NOT mask water\n")
  else
    cat(sprintf("  Water mask loaded: %d features\n", nrow(water_vect)))
}
.mask_water <- function(r) {
  if (is.null(r) || is.null(water_vect)) return(r)
  wv <- tryCatch(
    if (!terra::same.crs(water_vect, r))
      terra::project(water_vect, terra::crs(r)) else water_vect,
    error = function(e) NULL)
  if (is.null(wv)) return(r)
  tryCatch(terra::mask(r, wv, inverse = TRUE), error = function(e) r)
}

# Uniform map typography (shared across all map sections)
MAP_CEX_MAIN <- 1.3    # title
MAP_LEG_CEX  <- 0.95   # legend
MAP_AXIS_CEX <- 0.9    # axes / ticks

# -- Output directories --------------------------------------------------------
monthly_map_dir <- file.path(dir_maps, "monthly")
annual_map_dir  <- file.path(dir_maps, "annual")
unc_map_dir     <- file.path(dir_maps, "uncertainty")
for (d in c(monthly_map_dir, annual_map_dir, unc_map_dir))
  if (!dir.exists(d)) dir.create(d, recursive = TRUE)

risk_colors <- colorRampPalette(c(
  "#00FF00","#7FFF00","#FFFF00","#FFD700","#FFA500",
  "#FF7F00","#FF4500","#FF0000","#DC143C","#8B0000"))(100)

uncertainty_colors <- colorRampPalette(c(
  "#00FF00","#7FFF00","#FFFF00","#FFD700","#FFA500",
  "#FF7F00","#FF4500","#FF0000","#DC143C","#8B0000"))(100)

# -- Model availability --------------------------------------------------------
models_available <- c(
  RF      = exists("final_rf")  && !is.null(final_rf),
  XGBoost = exists("final_xgb") && !is.null(final_xgb),
  BRT     = exists("final_brt") && !is.null(final_brt))
cat(sprintf("Models available : %s\n",
            paste(names(models_available)[models_available], collapse=", ")))
cat(sprintf("predictor_cols   : %s\n",
            paste(predictor_cols, collapse=", ")))
cat(sprintf("Lag predictors      : %s\n\n",
            paste(grep("_lag[0-9]+$", predictor_cols, value = TRUE),
                  collapse=", ")))

# -- Validate softmax_w names match available models --------------------------
avail_model_names <- names(models_available)[models_available]
softmax_w_aligned <- softmax_w[intersect(names(softmax_w), avail_model_names)]
if (length(softmax_w_aligned) == 0L) {
  cat("WARNING: softmax_w names do not match model names — using equal weights\n")
  softmax_w_aligned <- setNames(
    rep(1/length(avail_model_names), length(avail_model_names)),
    avail_model_names)
} else {
  softmax_w_aligned <- softmax_w_aligned / sum(softmax_w_aligned)
}
cat(sprintf("Softmax weights  : %s\n\n",
            paste(sprintf("%s=%.3f", names(softmax_w_aligned),
                          softmax_w_aligned), collapse=", ")))

# ==============================================================================
# 2.10.1  HELPERS
# ==============================================================================

# Safe resample to topography grid, with CRS alignment
.safe_resample <- function(r, label = "") {
  tryCatch({
    if (!terra::same.crs(r, topography))
      r <- terra::project(r, terra::crs(topography), method = "bilinear")
    terra::resample(r, topography, method = "bilinear")
  }, error = function(e) {
    cat(sprintf("  [WARN] resample failed (%s): %s\n", label, e$message))
    NULL
  })
}

# -- Map a lag predictor's base name to its clim_means key --------------------
# Mirrors the clim_key switch used by .get_lag_raster() in section 1.1.
.lag_clim_key <- function(base_var) {
  switch(base_var,
         "precip" = "precip_mm",
         "ndvi"   = "NDVI",
         "mndwi"  = "MNDWI",
         base_var)            # tmin_c -> tmin_c
}

# -- Discrete lag raster builder -----------------------------------------------
# For a predictor like "precip_lag1" / "precip_lag2" and prediction month
# m_num, return the driver's climatological raster for the lagged calendar
# month, resampled to the topography grid and named to match the predictor.
#
# OFFSET CONVENTION (must match the training-side lag construction in 1.5/1.7):
#   lag k  ->  calendar month ((m_num - 1 - k) %% 12) + 1   (circular wrap)
#   i.e. lag1 = previous month, lag2 = two months back, Jan(1) lag1 -> Dec(12).
#
# Returns NULL if the required climatology layer is unavailable.
.build_lag_raster <- function(pred_name, m_num) {
  base_var <- sub("_lag[0-9]+$", "", pred_name)            # e.g. precip, tmin_c
  lag_k    <- suppressWarnings(
    as.integer(sub(".*_lag([0-9]+)$", "\\1", pred_name)))  # e.g. 1, 2
  m_int    <- as.integer(m_num)
  
  if (is.na(lag_k)) {
    cat(sprintf("  [WARN] could not parse lag number from '%s'\n", pred_name))
    return(NULL)
  }
  
  clim_key <- .lag_clim_key(base_var)
  if (is.null(clim_means[[clim_key]])) {
    cat(sprintf("  [WARN] clim_means[[\"%s\"]] missing — cannot build %s\n",
                clim_key, pred_name))
    return(NULL)
  }
  
  lag_m <- ((m_int - 1L - lag_k) %% 12L) + 1L   # circular wrap; lag1 = prev month
  r_lag <- tryCatch(clim_means[[clim_key]][[lag_m]], error = function(e) NULL)
  if (is.null(r_lag)) {
    cat(sprintf("  [WARN] clim_means[[\"%s\"]][[%d]] missing (%s)\n",
                clim_key, lag_m, pred_name))
    return(NULL)
  }
  r_res <- .safe_resample(
    r_lag, sprintf("%s (lag%d -> m%02d)", pred_name, lag_k, lag_m))
  if (is.null(r_res)) return(NULL)
  names(r_res) <- pred_name
  r_res
}

# -- Prediction helper: run one model on a complete-case matrix ---------------
.run_model <- function(model_name, pred_matrix, pred_df) {
  tryCatch({
    if (model_name == "RF") {
      as.numeric(predict(final_rf, pred_df, type = "prob")[, "1"])
    } else if (model_name == "XGBoost") {
      as.numeric(predict(final_xgb,
                         xgboost::xgb.DMatrix(data = as.matrix(pred_matrix))))
    } else if (model_name == "BRT") {
      bv  <- if (!is.null(final_brt$var.names)) final_brt$var.names else
        names(final_brt$contributions)
      bv_ok <- intersect(bv, colnames(pred_df))
      as.numeric(predict(final_brt,
                         newdata = pred_df[, bv_ok, drop = FALSE],
                         n.trees = final_brt$gbm.call$best.trees,
                         type    = "response"))
    } else stop(sprintf("Unknown model: %s", model_name))
  }, error = function(e) {
    cat(sprintf("    [FAIL] %s prediction: %s\n", model_name, e$message))
    rep(NA_real_, nrow(pred_matrix))
  })
}

# -- PNG map saver -------------------------------------------------------------
.save_map <- function(r, out_dir, fname_base, title,
                      colors = risk_colors, zlim = c(0,1)) {
  tryCatch({
    png(file.path(out_dir, paste0(fname_base, ".png")),
        width = 10, height = 8, units = "in", res = 300)
    terra::plot(r, col = colors, range = zlim,
                main = title, xlab = "Longitude", ylab = "Latitude",
                legend = "bottomright", mar = c(3.1,3.1,2.1,1.5),
                cex.main = MAP_CEX_MAIN,
                plg = list(cex = MAP_LEG_CEX),
                pax = list(cex.axis = MAP_AXIS_CEX))
    dev.off()
    cat(sprintf("    [OK] %s.png\n", fname_base))
  }, error = function(e) {
    if (dev.cur() > 1L) dev.off()
    cat(sprintf("    [FAIL] %s.png — %s\n", fname_base, e$message))
  })
}

# ==============================================================================
# 2.10.2  CORE PREDICTION ENGINE
# Builds env stack for one month, then predicts with each available model.
# Lag features are constructed from clim_means via .build_lag_raster().
# Non-lag predictors (topo, LC, livestock, current-month climate) are added
# directly.
# ==============================================================================
.predict_month <- function(m_num) {
  mname <- month.name[m_num]
  m_int <- as.integer(m_num)
  cat(sprintf("  [%s] building env stack ...\n", mname))
  
  # -- Base layers: topography ------------------------------------------------
  topo_res <- .safe_resample(topography, "topography")
  if (is.null(topo_res)) {
    cat(sprintf("    [SKIP] %s — topography resample failed\n", mname))
    return(NULL)
  }
  
  # -- Land cover -------------------------------------------------------------
  lc_res <- .safe_resample(mean_lc_raster, "LC")
  if (is.null(lc_res)) {
    cat(sprintf("    [SKIP] %s — LC resample failed\n", mname))
    return(NULL)
  }
  
  # -- Livestock --------------------------------------------------------------
  ls_res <- .safe_resample(ruminant_density, "livestock")
  if (!is.null(ls_res)) names(ls_res) <- "ruminant_density"
  
  # -- Weather raster for this month (current month, lag 0) -------------------
  wr <- tryCatch(monthly_weather_cache[[m_int]],
                 error = function(e) NULL)
  if (is.null(wr)) {
    cat(sprintf("    [SKIP] %s — monthly_weather_cache[[%d]] missing\n",
                mname, m_int))
    return(NULL)
  }
  wr_res <- .safe_resample(wr, sprintf("weather m%02d", m_int))
  if (is.null(wr_res)) {
    cat(sprintf("    [SKIP] %s — weather resample failed\n", mname))
    return(NULL)
  }
  
  # -- Build stack from non-lag predictors first ------------------------------
  base_stack <- topo_res
  if (!is.null(lc_res))  base_stack <- c(base_stack, lc_res)
  if (!is.null(ls_res))  base_stack <- c(base_stack, ls_res)
  if (!is.null(wr_res))  base_stack <- c(base_stack, wr_res)  # lag-0 climate
  
  # -- Add lag layers ---------------------------------------------------------
  lag_added  <- character(0)
  lag_failed <- character(0)
  
  for (pred in predictor_cols) {
    if (!grepl("_lag[0-9]+$", pred)) next        # only discrete-lag predictors
    if (pred %in% names(base_stack)) next        # already present somehow
    
    lag_r <- .build_lag_raster(pred, m_int)
    if (!is.null(lag_r)) {
      base_stack <- c(base_stack, lag_r)
      lag_added  <- c(lag_added, pred)
    } else {
      lag_failed <- c(lag_failed, pred)
    }
  }
  
  if (length(lag_failed) > 0L)
    cat(sprintf("    [WARN] lag build failed for: %s\n",
                paste(lag_failed, collapse=", ")))
  
  # -- Check predictor coverage -----------------------------------------------
  avail_preds <- intersect(predictor_cols, names(base_stack))
  miss_preds  <- setdiff(predictor_cols, names(base_stack))
  if (length(miss_preds) > 0L)
    cat(sprintf("    [WARN] missing predictors (%d): %s\n",
                length(miss_preds), paste(miss_preds, collapse=", ")))
  if (length(avail_preds) == 0L) {
    cat(sprintf("    [SKIP] %s — no predictors available\n", mname))
    return(NULL)
  }
  
  cat(sprintf("    stack ready: %d / %d predictors\n",
              length(avail_preds), length(predictor_cols)))
  
  # -- Extract to data frame --------------------------------------------------
  env_df   <- as.data.frame(
    terra::values(base_stack[[avail_preds]], mat = TRUE, na.rm = FALSE))
  complete <- complete.cases(env_df)
  cat(sprintf("    complete pixels: %d / %d (%.1f%%)\n",
              sum(complete), nrow(env_df),
              100 * sum(complete) / max(nrow(env_df), 1L)))
  
  if (sum(complete) == 0L) {
    cat(sprintf("    [SKIP] %s — no complete pixels\n", mname))
    return(NULL)
  }
  
  pm <- as.matrix(env_df[complete, , drop = FALSE])
  storage.mode(pm) <- "numeric"
  pd <- as.data.frame(pm)
  
  # -- Run each model ---------------------------------------------------------
  model_preds <- list()
  
  for (ml in c("RF","XGBoost","BRT")) {
    if (!models_available[[ml]]) next
    pv <- .run_model(ml, pm, pd)
    if (!all(is.na(pv))) {
      # Build output raster
      preds_full        <- rep(NA_real_, nrow(env_df))
      preds_full[complete] <- pmax(0, pmin(1, pv))
      r_out             <- topography[[1L]]
      terra::values(r_out) <- preds_full
      names(r_out)      <- sprintf("%s_%s", ml, mname)
      r_out             <- .mask_water(r_out)   # blank lakes (full mask)
      model_preds[[ml]] <- r_out
      cat(sprintf("    [OK] %s — mean=%.4f\n", ml,
                  mean(pv, na.rm = TRUE)))
    }
  }
  
  if (length(model_preds) == 0L) {
    cat(sprintf("    [SKIP] %s — all models failed\n", mname))
    return(NULL)
  }
  
  avail <- names(model_preds)
  
  # -- Unweighted ensemble ----------------------------------------------------
  if (length(avail) >= 2L) {
    ens_unw        <- mean(terra::rast(model_preds[avail]), na.rm = TRUE)
    names(ens_unw) <- sprintf("Ensemble_%s", mname)
    model_preds[["Ensemble"]] <- ens_unw
  } else {
    model_preds[["Ensemble"]] <- model_preds[[avail[1L]]]
  }
  
  # -- Softmax-weighted ensemble ----------------------------------------------
  w_avail <- softmax_w_aligned[intersect(names(softmax_w_aligned), avail)]
  if (length(w_avail) >= 2L) {
    w_avail <- w_avail / sum(w_avail)
    stk     <- terra::rast(model_preds[names(w_avail)])
    ens_w   <- stk[[1L]] * 0
    for (i in seq_along(w_avail))
      ens_w <- ens_w + stk[[i]] * w_avail[i]
    names(ens_w) <- sprintf("Ensemble_weighted_%s", mname)
    model_preds[["Ensemble_weighted"]] <- ens_w
  } else {
    model_preds[["Ensemble_weighted"]] <- model_preds[["Ensemble"]]
  }
  
  # -- Save weighted ensemble PNG ---------------------------------------------
  .save_map(model_preds[["Ensemble_weighted"]],
            monthly_map_dir,
            sprintf("suitability_%02d_%s_Ensemble_weighted", m_int, mname),
            sprintf("RVF Suitability — %s | Ensemble (weighted)", mname))
  
  model_preds
}

# ==============================================================================
# 2.10.3  MAIN PREDICTION LOOP
# ==============================================================================
cat("Starting monthly prediction loop...\n\n")
monthly_maps <- list()

for (m_num in valid_months) {
  result <- tryCatch(
    .predict_month(m_num),
    error = function(e) {
      cat(sprintf("  [ERROR] month %d: %s\n", m_num, e$message))
      NULL
    })
  
  if (!is.null(result)) {
    for (ml in names(result)) {
      if (is.null(monthly_maps[[ml]])) monthly_maps[[ml]] <- vector("list", 12L)
      monthly_maps[[ml]][[m_num]] <- result[[ml]]
    }
  }
}

valid_ew <- which(!sapply(monthly_maps[["Ensemble_weighted"]], is.null))
cat(sprintf("\nMonthly maps complete: %d / %d months\n\n",
            length(valid_ew), length(valid_months)))

if (length(valid_ew) == 0L)
  stop("No monthly maps produced — check warnings above. Cannot build annual maps.")

# ==============================================================================
# 2.10.4  ANNUAL MEAN MAPS
# ==============================================================================
cat("Building annual mean maps...\n")
annual_maps <- list()

for (ml in c("RF","XGBoost","BRT","Ensemble","Ensemble_weighted")) {
  if (is.null(monthly_maps[[ml]])) next
  valid_m <- which(!sapply(monthly_maps[[ml]], is.null))
  if (length(valid_m) == 0L) next
  
  tryCatch({
    ann_r        <- mean(terra::rast(monthly_maps[[ml]][valid_m]), na.rm = TRUE)
    names(ann_r) <- sprintf("annual_%s", ml)
    annual_maps[[ml]] <- ann_r
    .save_map(ann_r, annual_map_dir,
              sprintf("annual_%s", ml),
              sprintf("Annual RVF Suitability — %s\n(mean of %d months)",
                      ml, length(valid_m)))
    cat(sprintf("  %s: %d months -> mean=%.4f\n", ml, length(valid_m),
                mean(terra::values(ann_r, mat=FALSE), na.rm=TRUE)))
  }, error = function(e)
    cat(sprintf("  [FAIL] annual %s: %s\n", ml, e$message)))
}

# ==============================================================================
# 2.10.5  UNCERTAINTY MAP (CV across individual models)
# ==============================================================================
ind_annual <- annual_maps[intersect(c("RF","XGBoost","BRT"),
                                    names(annual_maps))]
ind_annual <- ind_annual[!sapply(ind_annual, is.null)]

if (length(ind_annual) >= 2L) {
  tryCatch({
    ind_stack <- terra::rast(ind_annual)
    sd_r      <- terra::stdev(ind_stack)
    mn_r      <- mean(ind_stack, na.rm = TRUE)
    unc_r     <- terra::ifel(mn_r > 0, sd_r / mn_r, NA)
    names(unc_r) <- "prediction_uncertainty_cv"
    .save_map(unc_r, unc_map_dir, "prediction_uncertainty",
              sprintf("Prediction Uncertainty (CV across %d models)",
                      length(ind_annual)),
              colors = uncertainty_colors, zlim = NULL)
  }, error = function(e)
    cat(sprintf("Uncertainty map failed: %s\n", e$message)))
}

# ==============================================================================
# 2.10.6  RISK CATEGORY SUMMARY TABLE
# ==============================================================================
ew_key <- if (!is.null(annual_maps[["Ensemble_weighted"]])) "Ensemble_weighted" else
  if (!is.null(annual_maps[["Ensemble"]])) "Ensemble" else NULL

if (!is.null(ew_key)) {
  tryCatch({
    av <- na.omit(terra::values(annual_maps[[ew_key]], mat = FALSE))
    risk_df <- data.frame(
      risk_category = c("Very Low","Low","Medium","High","Very High"),
      pixel_count   = as.numeric(table(cut(
        av, breaks = c(0,.2,.4,.6,.8,1),
        labels = c("Very Low","Low","Medium","High","Very High"),
        include.lowest = TRUE))))
    risk_df$percentage <- round(
      risk_df$pixel_count / sum(risk_df$pixel_count) * 100, 2)
    write.csv(risk_df,
              file.path(dir_tables, "annual_risk_category_summary.csv"),
              row.names = FALSE)
    cat("\nRisk category summary:\n"); print(risk_df)
  }, error = function(e)
    cat(sprintf("Risk summary failed: %s\n", e$message)))
}

# ==============================================================================
# 2.10.7  RUNTIME SUMMARY
# ==============================================================================
cat(sprintf("\n-- Section 2.10 output summary -------------------------\n"))
cat(sprintf("  monthly/    : %d weighted ensemble maps\n", length(valid_ew)))
cat(sprintf("  annual/     : %d model annual maps\n",      length(annual_maps)))
cat(sprintf("  uncertainty : %s\n",
            if (length(ind_annual)>=2L) "CV map saved" else "skipped (<2 models)"))
cat(sprintf("--------------------------------------------------------\n\n"))

.log(sprintf("Section 2.10 complete — %d monthly maps, %d annual maps",
             length(valid_ew), length(annual_maps)))

cat("===================================================\n")
cat("SECTION 2.10 COMPLETE\n")
cat("Proceed to section_2_11_district_risk.R\n")
cat("===================================================\n\n")





############################################
# SECTION 2.11 — DISTRICT-LEVEL RISK
# REQUIRES: monthly_maps, annual_maps,
#   RISK_THRESHOLD, output_dir,
#   dir_tables, dir_figures, .log
############################################

cat("===================================================\n")
cat("SECTION 2.11 — DISTRICT-LEVEL RISK ASSESSMENT\n")
cat("===================================================\n\n")

# ── Required objects ──────────────────────────────────────────────────────────
required_objects <- c("monthly_maps","RISK_THRESHOLD",
                      "output_dir","dir_tables","dir_figures",".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Section 2.11 — missing objects:", paste(missing_obj, collapse=", ")))

if (!is.numeric(RISK_THRESHOLD) || RISK_THRESHOLD <= 0 || RISK_THRESHOLD >= 1) {
  cat(sprintf("WARNING: RISK_THRESHOLD=%.4f outside (0,1) — reset to 0.5\n",
              RISK_THRESHOLD))
  RISK_THRESHOLD <- 0.5
}

# ── Packages ──────────────────────────────────────────────────────────────────
for (pkg in c("sf","terra","fields")) {
  if (!requireNamespace(pkg, quietly = TRUE))
    stop(sprintf("Package '%s' required but not installed.", pkg))
}

has_plotly <- requireNamespace("plotly",      quietly = TRUE) &&
  requireNamespace("htmlwidgets", quietly = TRUE)
if (!has_plotly)
  cat("NOTE: plotly/htmlwidgets not available — interactive map skipped\n\n")

# ── Output directories ────────────────────────────────────────────────────────
subregional_dir <- file.path(dir_figures, "subregional_heatmaps")
if (!dir.exists(subregional_dir)) dir.create(subregional_dir, recursive = TRUE)

# ── Ensemble key ──────────────────────────────────────────────────────────────
ensemble_key <- if ("Ensemble_weighted" %in% names(monthly_maps))
  "Ensemble_weighted" else if ("Ensemble" %in% names(monthly_maps))
    "Ensemble" else NULL
if (is.null(ensemble_key))
  stop("No ensemble maps found in monthly_maps. Run section 2.10 first.")
cat(sprintf("Ensemble key : %s\n", ensemble_key))

ens_months <- which(!sapply(monthly_maps[[ensemble_key]], is.null))
cat(sprintf("Months       : %s\n\n",
            paste(month.name[ens_months], collapse=", ")))

# ══════════════════════════════════════════════════════════════════════════════
# 2.11.1  LOAD UGANDA DISTRICTS SHAPEFILE
# ══════════════════════════════════════════════════════════════════════════════
cat("Loading Uganda districts shapefile...\n")

shapefile_path <- "C:/personal/personal/QGIS/shapefile uganda districts/Uganda_Districts-2020---136-wgs84.shp"

if (!file.exists(shapefile_path))
  stop(sprintf("Shapefile not found:\n  %s", shapefile_path))

uganda_districts <- tryCatch(
  sf::st_read(shapefile_path, quiet = TRUE),
  error = function(e) stop(sprintf("Shapefile load failed: %s", e$message)))

cat(sprintf("Districts loaded : %d\n", nrow(uganda_districts)))
cat(sprintf("Columns          : %s\n", paste(names(uganda_districts), collapse=", ")))

# District name column
district_name_col <- NULL
for (col in c("District","dname2019","DISTRICT","Name","NAME",
              "District_N","ADM2_EN","ADM2_NAME","admin2Name","NAME_2")) {
  if (col %in% names(uganda_districts)) { district_name_col <- col; break }
}
if (is.null(district_name_col)) {
  char_cols <- names(uganda_districts)[
    sapply(sf::st_drop_geometry(uganda_districts), is.character)]
  if (length(char_cols) > 0L) {
    district_name_col <- char_cols[1L]
    cat(sprintf("WARNING: fallback district name column: '%s'\n",
                district_name_col))
  } else stop("No character column found for district names.")
}
cat(sprintf("Name column      : '%s'\n\n", district_name_col))

tryCatch({
  png(file.path(dir_figures, "uganda_districts_local.png"),
      width = 12, height = 10, units = "in", res = 300)
  plot(uganda_districts$geometry,
       main = sprintf("Uganda Districts (%d)", nrow(uganda_districts)),
       col = "lightblue", border = "black", lwd = 0.5)
  dev.off()
  cat("District boundary map saved.\n\n")
}, error = function(e) {
  if (dev.cur() > 1L) dev.off()
  cat(sprintf("District map failed: %s\n\n", e$message))
})

# ══════════════════════════════════════════════════════════════════════════════
# 2.11.2  CLEAN DISTRICT NAMES
# ══════════════════════════════════════════════════════════════════════════════
.clean_district <- function(name) {
  if (is.na(name)) return(NA_character_)
  x <- trimws(as.character(name))
  x <- gsub(" City$",         "", x, ignore.case = TRUE)
  x <- gsub(" District$",     "", x, ignore.case = TRUE)
  x <- gsub(" Municipality$", "", x, ignore.case = TRUE)
  x <- gsub("_", " ", x)
  tools::toTitleCase(tolower(x))
}

uganda_districts$district_clean <- vapply(
  uganda_districts[[district_name_col]], .clean_district, character(1L))
cat(sprintf("Unique cleaned districts: %d\n\n",
            length(unique(uganda_districts$district_clean))))

# ══════════════════════════════════════════════════════════════════════════════
# 2.11.3  SUBREGION ASSIGNMENT
# ══════════════════════════════════════════════════════════════════════════════
cat("Assigning subregions...\n")

manual_subregion_list <- list(
  "Kampala"       = c("Kampala","Wakiso","Mukono"),
  "Buganda North" = c("Luwero","Nakasongola","Kayunga","Mityana","Mubende",
                      "Kiboga","Kyankwanzi","Nakaseke"),
  "Buganda South" = c("Masaka","Rakai","Kalungu","Bukomansimbi","Lwengo",
                      "Sembabule","Gomba","Butambala","Kalangala","Kyotera"),
  "Busoga"        = c("Jinja","Kamuli","Iganga","Bugiri","Mayuge","Namutumba",
                      "Kaliro","Buyende","Luuka","Namayingo","Busiki"),
  "Bukedi"        = c("Tororo","Busia","Butaleja","Budaka","Pallisa","Kibuku",
                      "Butebo","Budadiri"),
  "Elgon"         = c("Mbale","Sironko","Manafwa","Kapchorwa","Kween","Bukwo",
                      "Bududa","Bulambuli"),
  "Teso"          = c("Soroti","Kumi","Katakwi","Ngora","Amuria","Serere",
                      "Bukedea","Kaberamaido","Kalaki"),
  "Karamoja"      = c("Moroto","Kotido","Kaabong","Napak","Amudat","Nabilatuk",
                      "Abim","Nakapiripirit"),
  "Acholi"        = c("Gulu","Kitgum","Pader","Amuru","Nwoya","Lamwo",
                      "Agago","Omoro"),
  "Lango"         = c("Lira","Apac","Dokolo","Amolatar","Alebtong","Otuke",
                      "Kole","Oyam","Kwania"),
  "West Nile"     = c("Arua","Adjumani","Moyo","Yumbe","Koboko","Nebbi",
                      "Zombo","Pakwach","Maracha","Terego","Madi-Okollo"),
  "Bunyoro"       = c("Hoima","Masindi","Kiryandongo","Kikuube","Kakumiro",
                      "Kagadi","Buliisa"),
  "Toro"          = c("Fort Portal","Kabarole","Bunyangabu","Kyenjojo",
                      "Kyegegwa","Kamwenge","Kitagwenda","Ntoroko"),
  "Ankole"        = c("Mbarara","Bushenyi","Ntungamo","Kiruhura","Ibanda",
                      "Mitooma","Rubirizi","Sheema","Buhweju","Kazo"),
  "Kigezi"        = c("Kabale","Kisoro","Kanungu","Rukungiri","Rubanda",
                      "Rukiga","Lamwo")
)

district_to_subregion <- unlist(lapply(
  names(manual_subregion_list),
  function(sub) setNames(rep(sub, length(manual_subregion_list[[sub]])),
                         manual_subregion_list[[sub]])))

region_lookup <- list(
  Central  = c("Kampala","Buganda North","Buganda South"),
  Eastern  = c("Busoga","Bukedi","Elgon","Teso","Karamoja"),
  Northern = c("Acholi","Lango","West Nile"),
  Western  = c("Bunyoro","Toro","Ankole","Kigezi"))

district_to_region <- sapply(district_to_subregion, function(sub) {
  for (reg in names(region_lookup))
    if (sub %in% region_lookup[[reg]]) return(reg)
  "Unknown"
})

uganda_districts$subregion <- district_to_subregion[uganda_districts$district_clean]
uganda_districts$region    <- district_to_region[uganda_districts$subregion]

unassigned <- is.na(uganda_districts$subregion)
if (any(unassigned)) {
  cat(sprintf("Unassigned districts (%d):\n", sum(unassigned)))
  print(unique(uganda_districts$district_clean[unassigned]))
  uganda_districts$subregion[unassigned] <- "Other"
  uganda_districts$region[unassigned]    <- "Unknown"
}

tryCatch({
  centroids <- sf::st_coordinates(sf::st_centroid(sf::st_geometry(uganda_districts)))
  uganda_districts$centroid_lon <- centroids[, "X"]
  uganda_districts$centroid_lat <- centroids[, "Y"]
}, error = function(e)
  cat(sprintf("Centroid calc failed: %s\n", e$message)))

cat(sprintf("Subregions: %d unique\n\n",
            length(unique(uganda_districts$subregion[!is.na(uganda_districts$subregion)]))))

assign("uganda_districts", uganda_districts, envir = .GlobalEnv)

dist_vect <- tryCatch(terra::vect(uganda_districts),
                      error = function(e) {
                        cat(sprintf("SpatVector failed: %s\n", e$message)); NULL
                      })
assign("dist_vect", dist_vect, envir = .GlobalEnv)
if (is.null(dist_vect))
  stop("dist_vect is NULL — cannot proceed.")

# ══════════════════════════════════════════════════════════════════════════════
# 2.11.4  ZONAL EXTRACTION
# ══════════════════════════════════════════════════════════════════════════════
cat("Extracting monthly risk per district...\n")
rec_list <- list()

for (m in ens_months) {
  ens_r <- monthly_maps[[ensemble_key]][[m]]
  if (is.null(ens_r)) next
  tryCatch({
    if (!terra::same.crs(ens_r, dist_vect))
      ens_r <- terra::project(ens_r, terra::crs(dist_vect))
    zs_mean <- terra::zonal(ens_r, dist_vect, fun = "mean", na.rm = TRUE)
    above_r <- terra::ifel(ens_r >= RISK_THRESHOLD, 1L, 0L)
    zs_prop <- terra::zonal(above_r, dist_vect, fun = "mean", na.rm = TRUE)
    df <- data.frame(
      district             = uganda_districts$district_clean,
      subregion            = uganda_districts$subregion,
      region               = uganda_districts$region,
      month_num            = m,
      month_name           = month.name[m],
      mean_risk            = round(zs_mean[[ncol(zs_mean)]], 4),
      prop_above_threshold = round(zs_prop[[ncol(zs_prop)]], 4),
      stringsAsFactors     = FALSE)
    rec_list[[length(rec_list) + 1L]] <- df
    cat(sprintf("  %s: mean=%.4f\n", month.name[m],
                mean(df$mean_risk, na.rm=TRUE)))
  }, error = function(e)
    cat(sprintf("  [FAIL] %s: %s\n", month.name[m], e$message)))
}

if (length(rec_list) == 0L)
  stop("No zonal statistics computed.")

dist_monthly <- do.call(rbind, rec_list)
rownames(dist_monthly) <- NULL
cat(sprintf("\nRecords: %d | Districts: %d | Months: %d\n",
            nrow(dist_monthly),
            length(unique(dist_monthly$district)),
            length(unique(dist_monthly$month_num))))

write.csv(dist_monthly,
          file.path(dir_tables, "district_risk_monthly.csv"),
          row.names = FALSE)
assign("dist_monthly", dist_monthly, envir = .GlobalEnv)

# ══════════════════════════════════════════════════════════════════════════════
# 2.11.5  ANNUAL MEAN PER DISTRICT
# ══════════════════════════════════════════════════════════════════════════════
dist_annual <- aggregate(
  cbind(mean_risk, prop_above_threshold) ~ district + subregion + region,
  data = dist_monthly, FUN = mean, na.rm = TRUE)
dist_annual <- dist_annual[order(-dist_annual$mean_risk), ]
dist_annual$rank <- seq_len(nrow(dist_annual))
dist_annual$risk_category <- cut(
  dist_annual$mean_risk,
  breaks = c(0,.2,.4,.6,.8,1),
  labels = c("Very Low","Low","Moderate","High","Very High"),
  include.lowest = TRUE)

write.csv(dist_annual,
          file.path(dir_tables, "district_annual_risk_ranking.csv"),
          row.names = FALSE)
assign("dist_annual", dist_annual, envir = .GlobalEnv)

cat("\nTop 10 highest-risk districts:\n")
print(head(dist_annual[, c("rank","district","subregion",
                           "mean_risk","risk_category")], 10))

# ══════════════════════════════════════════════════════════════════════════════
# 2.11.6  SUBREGIONAL HEATMAPS  (fields::image.plot — no legend truncation)
# ══════════════════════════════════════════════════════════════════════════════
cat("\nCreating subregional heatmaps...\n")
risk_hm_pal      <- colorRampPalette(c("white","yellow","orange","red"))(100)
valid_subregions <- sort(unique(dist_monthly$subregion))
n_hm_saved       <- 0L

for (sub in valid_subregions) {
  
  sub_data     <- dist_monthly[dist_monthly$subregion == sub, ]
  valid_data   <- sub_data[!is.na(sub_data$prop_above_threshold), ]
  districts_in <- sort(unique(sub_data$district))
  png_path     <- file.path(subregional_dir,
                            sprintf("heatmap_%s.png", gsub(" ","_", sub)))
  
  tryCatch({
    hm_mat <- matrix(NA_real_,
                     nrow = length(districts_in), ncol = 12L,
                     dimnames = list(districts_in, month.abb))
    for (i in seq_len(nrow(valid_data))) {
      d   <- valid_data$district[i]
      m_i <- valid_data$month_num[i]
      v   <- valid_data$prop_above_threshold[i]
      if (!is.na(d) && !is.na(m_i) && !is.na(v) &&
          m_i >= 1L && m_i <= 12L && d %in% districts_in)
        hm_mat[d, month.abb[m_i]] <- v
    }
    if (sum(!is.na(hm_mat)) == 0L) {
      cat(sprintf("  %s: no valid data — skipped\n", sub)); next
    }
    
    fig_h <- max(4, length(districts_in) * 0.5)
    
    png(png_path, width = 14, height = fig_h, units = "in", res = 300)
    par(mar = c(5, 12, 4, 2))
    
    fields::image.plot(
      x           = 1:12,
      y           = seq_along(districts_in),
      z           = t(hm_mat),
      col         = risk_hm_pal,
      zlim        = c(0, 1),
      xlab        = "Month",
      ylab        = "",
      main        = sprintf(
        "%s — Monthly District Risk\n(proportion of pixels above %.2f threshold)",
        sub, RISK_THRESHOLD),
      axes        = FALSE,
      legend.lab  = "Prop. at Risk",
      legend.cex  = 0.85,
      legend.width = 1.2,
      axis.args   = list(cex.axis = 0.8))
    
    axis(1, at = 1:12, labels = month.abb, cex.axis = 0.9)
    axis(2, at = seq_along(districts_in), labels = districts_in,
         las = 2, cex.axis = 0.85)
    box()
    dev.off()
    
    n_hm_saved <- n_hm_saved + 1L
    cat(sprintf("  %s: saved (%d districts)\n", sub, length(districts_in)))
    
  }, error = function(e) {
    if (dev.cur() > 1L) dev.off()
    cat(sprintf("  [FAIL] %s: %s\n", sub, e$message))
  })
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.11.7  INTERACTIVE NATIONAL HEATMAP (optional)
# ══════════════════════════════════════════════════════════════════════════════
if (has_plotly) {
  cat("\nCreating interactive national heatmap...\n")
  html_path <- file.path(output_dir, "interactive_national_heatmap.html")
  tryCatch({
    library(plotly); library(htmlwidgets)
    plot_data          <- dist_monthly
    plot_data$risk_pct <- round(plot_data$prop_above_threshold * 100, 1)
    p_int <- plotly::plot_ly(
      data = plot_data, x = ~month_name, y = ~district, z = ~risk_pct,
      type = "heatmap",
      colorscale = list(c(0,"white"),c(0.25,"yellow"),
                        c(0.5,"orange"),c(1,"red")),
      hovertemplate = "<b>%{y}</b><br>Month: %{x}<br>Risk: %{z}%<extra></extra>",
      showscale = TRUE) |>
      plotly::layout(
        title = list(
          text = sprintf(
            "Uganda District Risk<br><sub>Proportion above %.2f threshold</sub>",
            RISK_THRESHOLD), x = 0.5),
        xaxis  = list(title = "Month"),
        yaxis  = list(title = "District", tickfont = list(size = 8)),
        margin = list(l=150, r=50, t=100, b=50))
    htmlwidgets::saveWidget(p_int, file = html_path, selfcontained = TRUE)
    cat(sprintf("Interactive heatmap saved: %s\n", basename(html_path)))
  }, error = function(e)
    cat(sprintf("Interactive heatmap failed: %s\n", e$message)))
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.11.8  CHOROPLETH DISTRICT RISK MAP
# ══════════════════════════════════════════════════════════════════════════════
cat("\nCreating choropleth map...\n")
tryCatch({
  uganda_districts$annual_risk <- NA_real_
  mi <- match(uganda_districts$district_clean, dist_annual$district)
  uganda_districts$annual_risk[!is.na(mi)] <-
    dist_annual$mean_risk[mi[!is.na(mi)]]
  assign("uganda_districts", uganda_districts, envir = .GlobalEnv)
  
  png(file.path(dir_figures, "uganda_district_risk_map.png"),
      width = 12, height = 10, units = "in", res = 300)
  plot(uganda_districts["annual_risk"],
       main   = "Uganda Districts — Annual RVF Risk",
       sub    = sprintf(
         "Mean ensemble suitability | threshold=%.2f | %d districts",
         RISK_THRESHOLD, nrow(uganda_districts)),
       pal    = colorRampPalette(c("white","yellow","orange","red")),
       border = "grey30", lwd = 0.5)
  high_risk <- uganda_districts[
    !is.na(uganda_districts$annual_risk) &
      uganda_districts$annual_risk > 0.5, ]
  if (nrow(high_risk) > 0L) {
    ctrs <- sf::st_coordinates(sf::st_centroid(sf::st_geometry(high_risk)))
    text(ctrs[,"X"], ctrs[,"Y"], high_risk$district_clean,
         cex = 0.55, col = "black", pos = 3)
  }
  dev.off()
  cat("Choropleth map saved.\n")
}, error = function(e) {
  if (dev.cur() > 1L) dev.off()
  cat(sprintf("Choropleth failed: %s\n", e$message))
})

# ── Export shapefile ──────────────────────────────────────────────────────────
tryCatch(
  sf::st_write(uganda_districts,
               file.path(output_dir, "uganda_districts_with_risk.shp"),
               delete_layer = TRUE, quiet = TRUE),
  error = function(e)
    cat(sprintf("Shapefile export failed: %s\n", e$message)))

write.csv(dist_annual,
          file.path(dir_tables, "district_risk_annual.csv"),
          row.names = FALSE)

# ── Summary ───────────────────────────────────────────────────────────────────
cat(sprintf("\n── Section 2.11 output summary ─────────────────────────\n"))
cat(sprintf("  Districts          : %d\n",   nrow(uganda_districts)))
cat(sprintf("  Subregions         : %d\n",   length(valid_subregions)))
cat(sprintf("  Heatmaps saved     : %d\n",   n_hm_saved))
cat(sprintf("  district_risk_monthly.csv\n"))
cat(sprintf("  district_annual_risk_ranking.csv\n"))
cat(sprintf("  district_risk_annual.csv\n"))
cat(sprintf("  uganda_district_risk_map.png\n"))
cat(sprintf("  Global: uganda_districts, dist_vect, dist_monthly, dist_annual\n"))
cat(sprintf("────────────────────────────────────────────────────────\n\n"))

.log(sprintf("Section 2.11 complete — %d districts, %d subregions",
             length(unique(dist_monthly$district)),
             length(unique(dist_monthly$subregion))))

cat("===================================================\n")
cat("SECTION 2.11 COMPLETE\n")
cat("Proceed to section_2_12_seasonal_analysis.R\n")
cat("===================================================\n\n")





############################################
# SECTION 2.12 — SEASONAL ANALYSIS
# REQUIRES: monthly_maps, annual_maps,
#   valid_months, WET_MONTHS, DRY_MONTHS,
#   dir_maps, dir_figures, dir_tables, .log
# OPTIONAL: dist_vect, uganda_districts
#   (from 2.11 — enables district heatmaps)
############################################

cat("===================================================\n")
cat("SECTION 2.12 — SEASONAL ANALYSIS\n")
cat("===================================================\n\n")

# ── Required objects ──────────────────────────────────────────────────────────
required_objects <- c("monthly_maps","valid_months",
                      "WET_MONTHS","DRY_MONTHS",
                      "dir_maps","dir_figures","dir_tables",".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Section 2.12 — missing:", paste(missing_obj, collapse=", ")))

# Validate WET/DRY months
WET_MONTHS <- as.integer(WET_MONTHS[WET_MONTHS >= 1L & WET_MONTHS <= 12L])
DRY_MONTHS <- as.integer(DRY_MONTHS[DRY_MONTHS >= 1L & DRY_MONTHS <= 12L])
if (length(WET_MONTHS) == 0L) stop("WET_MONTHS is empty or all invalid.")
if (length(DRY_MONTHS) == 0L) stop("DRY_MONTHS is empty or all invalid.")

# Downstream objects from 2.11 — optional
has_dist_vect      <- exists("dist_vect")      && !is.null(dist_vect)
has_ug_districts   <- exists("uganda_districts") && !is.null(uganda_districts)
if (!has_dist_vect || !has_ug_districts)
  cat("NOTE: dist_vect / uganda_districts not found — district heatmaps skipped.\n\n")

# ── .draw_gradient_legend guard ───────────────────────────────────────────────
# Defined in 2.11; redefine here if running standalone
if (!exists(".draw_gradient_legend")) {
  .draw_gradient_legend <- function(col_pal, zlim = c(0,1),
                                    label = "Risk", n_ticks = 5) {
    usr          <- par("usr")
    legend_left  <- usr[2] + (usr[2]-usr[1]) * 0.02
    legend_right <- legend_left + (usr[2]-usr[1]) * 0.04
    legend_bot   <- usr[3]; legend_top <- usr[4]
    n_col        <- length(col_pal)
    y_seq        <- seq(legend_bot, legend_top, length.out = n_col + 1L)
    for (i in seq_len(n_col))
      rect(legend_left, y_seq[i], legend_right, y_seq[i+1L],
           col = col_pal[i], border = NA, xpd = TRUE)
    rect(legend_left, legend_bot, legend_right, legend_top,
         border = "grey30", lwd = 0.7, xpd = TRUE)
    tick_vals <- seq(zlim[1], zlim[2], length.out = n_ticks)
    tick_y    <- seq(legend_bot, legend_top, length.out = n_ticks)
    for (i in seq_len(n_ticks))
      text(legend_right + (usr[2]-usr[1])*0.01, tick_y[i],
           sprintf("%.2f", tick_vals[i]), adj = 0, cex = 0.65, xpd = TRUE)
    text(legend_left + (legend_right-legend_left)/2,
         legend_top + (usr[4]-usr[3])*0.03,
         label, adj = 0.5, cex = 0.7, xpd = TRUE, font = 2)
  }
}

# ── Output directories ────────────────────────────────────────────────────────
seasonal_dir <- file.path(dir_maps, "seasonal")
anom_dir     <- file.path(seasonal_dir, "monthly_anomaly_maps")
anom_hm_dir  <- file.path(dir_figures, "anomaly_heatmaps")
for (d in c(seasonal_dir, anom_dir, anom_hm_dir))
  if (!dir.exists(d)) dir.create(d, recursive = TRUE)

# ── Colour palettes ───────────────────────────────────────────────────────────
anom_pal  <- colorRampPalette(c(
  "#2166AC","#4393C3","#92C5DE","#D1E5F0","#FFFFFF",
  "#FDDBC7","#F4A582","#D6604D","#B2182B"))(100)
ratio_pal <- colorRampPalette(c(
  "#FFFFCC","#C7E9B4","#7FCDBB","#41B6C4",
  "#1D91C0","#225EA8","#0C2C84"))(100)
peak_pal  <- colorRampPalette(c(
  "#313695","#74ADD1","#FEE090","#F46D43","#A50026"))(12)
model_plot_cols <- c(
  RF="#2171B5", XGBoost="#238B45", BRT="#D94801",
  Ensemble_weighted="#756BB1", Ensemble="#9E7BBB")

# ── Primary model ─────────────────────────────────────────────────────────────
primary_model <- if ("Ensemble_weighted" %in% names(monthly_maps))
  "Ensemble_weighted" else if ("Ensemble" %in% names(monthly_maps))
    "Ensemble" else names(monthly_maps)[1L]
cat(sprintf("Primary model  : %s\n", primary_model))

primary_valid <- which(!sapply(monthly_maps[[primary_model]], is.null))
cat(sprintf("Valid months   : %s\n\n",
            paste(month.name[primary_valid], collapse=", ")))

if (length(primary_valid) == 0L)
  stop("No valid monthly maps found for primary model. Run section 2.10 first.")

available_model_labels <- names(monthly_maps)[
  !sapply(monthly_maps, function(ml) all(sapply(ml, is.null)))]

# ══════════════════════════════════════════════════════════════════════════════
# 2.12.1  MONTHLY PIXEL STATISTICS PER MODEL
# ══════════════════════════════════════════════════════════════════════════════
cat("Extracting monthly pixel statistics...\n")
seasonal_stats <- list()

for (ml in available_model_labels) {
  df <- data.frame(
    month_num  = valid_months,
    month_name = month.name[valid_months],
    model      = ml,
    mean_suit  = NA_real_,
    median_suit = NA_real_,
    p25 = NA_real_, p75 = NA_real_,
    stringsAsFactors = FALSE)
  for (i in seq_along(valid_months)) {
    m <- valid_months[i]
    r <- monthly_maps[[ml]][[m]]
    if (is.null(r)) next
    vals <- na.omit(terra::values(r, mat = FALSE))
    if (length(vals) == 0L) next
    df$mean_suit[i]    <- mean(vals)
    df$median_suit[i]  <- median(vals)
    df$p25[i]          <- quantile(vals, 0.25)
    df$p75[i]          <- quantile(vals, 0.75)
  }
  seasonal_stats[[ml]] <- df
}

seasonal_df <- do.call(rbind, seasonal_stats)
rownames(seasonal_df) <- NULL

# Compute anomaly without dplyr pipe — base R group operation
seasonal_df$annual_mean <- ave(seasonal_df$mean_suit,
                               seasonal_df$model,
                               FUN = function(x) mean(x, na.rm = TRUE))
seasonal_df$anomaly     <- seasonal_df$mean_suit - seasonal_df$annual_mean

write.csv(seasonal_df,
          file.path(dir_tables, "national_seasonal_data.csv"),
          row.names = FALSE)
cat("National seasonal data saved.\n\n")

# ══════════════════════════════════════════════════════════════════════════════
# 2.12.2  TWO-PANEL NATIONAL SEASONAL PROFILE
# ══════════════════════════════════════════════════════════════════════════════
cat("Building two-panel seasonal profile...\n")
tryCatch({
  x_labels  <- substr(month.name, 1, 3)
  wet_rects <- data.frame(
    xmin = WET_MONTHS - 0.5, xmax = WET_MONTHS + 0.5,
    ymin = -Inf,             ymax = Inf)
  
  ens_data <- seasonal_df[seasonal_df$model == primary_model, ]
  ens_full <- merge(data.frame(month_num = 1:12),
                    ens_data[, c("month_num","mean_suit","p25","p75","anomaly")],
                    by = "month_num", all.x = TRUE)
  
  # Panel A — absolute suitability
  p_abs <- ggplot2::ggplot() +
    ggplot2::geom_rect(data = wet_rects,
                       ggplot2::aes(xmin=xmin, xmax=xmax,
                                    ymin=ymin, ymax=ymax),
                       fill = "#E8F4FD", alpha = 0.6,
                       inherit.aes = FALSE) +
    ggplot2::geom_ribbon(data = ens_full,
                         ggplot2::aes(x=month_num, ymin=p25, ymax=p75),
                         fill = "#756BB1", alpha = 0.2) +
    {lapply(available_model_labels, function(ml) {
      d <- seasonal_df[seasonal_df$model == ml &
                         !is.na(seasonal_df$mean_suit), ]
      list(
        ggplot2::geom_line(data = d,
                           ggplot2::aes(x=month_num, y=mean_suit,
                                        colour=model, group=model),
                           linewidth = 1.1),
        ggplot2::geom_point(data = d,
                            ggplot2::aes(x=month_num, y=mean_suit,
                                         colour=model),
                            size = 2.2))
    })} +
    ggplot2::scale_colour_manual(
      values = model_plot_cols[names(model_plot_cols) %in%
                                 available_model_labels],
      name = "Model") +
    ggplot2::scale_x_continuous(breaks = 1:12, labels = x_labels) +
    ggplot2::labs(
      title    = "National Seasonal Risk Profile — Absolute Suitability",
      subtitle = "Shaded band = ensemble IQR | Blue = wet season",
      x = "Month", y = "Mean Suitability (0–1)") +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position  = "bottom",
                   panel.grid.minor = ggplot2::element_blank(),
                   plot.title       = ggplot2::element_text(face = "bold"))
  
  # Panel B — anomaly
  p_anom <- ggplot2::ggplot() +
    ggplot2::geom_rect(data = wet_rects,
                       ggplot2::aes(xmin=xmin, xmax=xmax,
                                    ymin=ymin, ymax=ymax),
                       fill = "#E8F4FD", alpha = 0.6,
                       inherit.aes = FALSE) +
    ggplot2::geom_hline(yintercept = 0, colour = "grey40",
                        linetype = "dashed", linewidth = 0.8) +
    {lapply(available_model_labels, function(ml) {
      d <- seasonal_df[seasonal_df$model == ml &
                         !is.na(seasonal_df$anomaly), ]
      list(
        ggplot2::geom_line(data = d,
                           ggplot2::aes(x=month_num, y=anomaly,
                                        colour=model, group=model),
                           linewidth = 1.1),
        ggplot2::geom_point(data = d,
                            ggplot2::aes(x=month_num, y=anomaly,
                                         colour=model),
                            size = 2.2))
    })} +
    ggplot2::scale_colour_manual(
      values = model_plot_cols[names(model_plot_cols) %in%
                                 available_model_labels],
      name = "Model") +
    ggplot2::scale_x_continuous(breaks = 1:12, labels = x_labels) +
    ggplot2::labs(
      title    = "National Seasonal Risk Profile — Anomaly",
      subtitle = "Positive = riskier than annual average | Blue = wet season",
      x = "Month", y = "Suitability Anomaly") +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(legend.position  = "bottom",
                   panel.grid.minor = ggplot2::element_blank(),
                   plot.title       = ggplot2::element_text(face = "bold"))
  
  combined_plot <- gridExtra::arrangeGrob(p_abs, p_anom, nrow = 2)
  ggplot2::ggsave(
    file.path(dir_figures, "national_seasonal_profile.png"),
    combined_plot, width = 12, height = 12, dpi = 300, bg = "white")
  cat("Two-panel seasonal profile saved.\n\n")
}, error = function(e)
  cat(sprintf("Seasonal profile failed: %s\n\n", e$message)))

# ══════════════════════════════════════════════════════════════════════════════
# 2.12.3  PIXEL-WISE ANNUAL MEAN
# ══════════════════════════════════════════════════════════════════════════════
annual_mean_r <- NULL
tryCatch({
  annual_mean_r        <- mean(terra::rast(
    monthly_maps[[primary_model]][primary_valid]), na.rm = TRUE)
  names(annual_mean_r) <- "annual_mean_suitability"
  cat(sprintf("Annual mean raster computed from %d months.\n",
              length(primary_valid)))
}, error = function(e)
  cat(sprintf("Annual mean raster failed: %s\n", e$message)))

# ══════════════════════════════════════════════════════════════════════════════
# 2.12.4  MONTHLY ANOMALY MAPS
# ══════════════════════════════════════════════════════════════════════════════
anomaly_maps_list <- vector("list", 12L)

if (!is.null(annual_mean_r)) {
  cat("Saving monthly anomaly maps...\n")
  n_anom_saved <- 0L
  for (m in primary_valid) {
    mname <- month.name[m]
    r_m   <- monthly_maps[[primary_model]][[m]]
    if (is.null(r_m)) next
    tryCatch({
      nat_mean_m <- mean(terra::values(r_m, mat=FALSE), na.rm=TRUE)  # single scalar
      anom_r     <- r_m - nat_mean_m                                  # national monthly mean
      names(anom_r) <- sprintf("anomaly_%s", mname)
      anomaly_maps_list[[m]] <- anom_r
      
      anom_vals <- na.omit(terra::values(anom_r, mat = FALSE))
      max_abs   <- max(abs(anom_vals), na.rm = TRUE)
      if (max_abs == 0) max_abs <- 0.01
      
      png(file.path(anom_dir,
                    sprintf("anomaly_%02d_%s.png", m, mname)),
          width = 10, height = 8, units = "in", res = 300)
      terra::plot(anom_r, col = anom_pal,
                  range = c(-max_abs, max_abs),
                  main  = sprintf(
                    "Suitability Anomaly — %s\n(positive = riskier than annual average)",
                    mname),
                  xlab = "Longitude", ylab = "Latitude",
                  legend = "bottomright", mar = c(3.1,3.1,2.5,1.5))
      dev.off()
      n_anom_saved <- n_anom_saved + 1L
    }, error = function(e) {
      if (dev.cur() > 1L) dev.off()
      cat(sprintf("  Anomaly %s failed: %s\n", mname, e$message))
    })
  }
  cat(sprintf("Anomaly maps saved: %d / %d months\n\n",
              n_anom_saved, length(primary_valid)))
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.12.5  WET / DRY SEASON MAPS
# ══════════════════════════════════════════════════════════════════════════════
wet_valid <- intersect(WET_MONTHS, primary_valid)
dry_valid <- intersect(DRY_MONTHS, primary_valid)
wet_mean  <- dry_mean <- NULL
seas_pal  <- colorRampPalette(c("#00FF00","#FFFF00","#FF0000","#8B0000"))(100)

for (seas_info in list(
  list(months = wet_valid, label = "Wet Season",
       name = "wet_season_mean",  fname = "wet_season_mean.png"),
  list(months = dry_valid, label = "Dry Season",
       name = "dry_season_mean",  fname = "dry_season_mean.png"))) {
  
  if (length(seas_info$months) == 0L) {
    cat(sprintf("%s: no valid months — skipped\n", seas_info$label)); next
  }
  tryCatch({
    r_seas        <- mean(terra::rast(
      monthly_maps[[primary_model]][seas_info$months]), na.rm = TRUE)
    names(r_seas) <- seas_info$name
    if (seas_info$label == "Wet Season") wet_mean <- r_seas
    else                                  dry_mean <- r_seas
    
    png(file.path(seasonal_dir, seas_info$fname),
        width = 10, height = 8, units = "in", res = 300)
    terra::plot(r_seas, col = seas_pal, range = c(0,1),
                main = sprintf("%s Mean Suitability\n(%s)",
                               seas_info$label,
                               paste(month.name[seas_info$months],
                                     collapse=", ")),
                axes = FALSE, box = FALSE)
    dev.off()
    cat(sprintf("%s map saved (%d months).\n",
                seas_info$label, length(seas_info$months)))
  }, error = function(e) {
    if (dev.cur() > 1L) dev.off()
    cat(sprintf("%s map failed: %s\n", seas_info$label, e$message))
  })
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.12.6  SEASONAL RISK RATIO MAP
# ══════════════════════════════════════════════════════════════════════════════
if (!is.null(wet_mean) && !is.null(dry_mean)) {
  tryCatch({
    dry_safe  <- terra::ifel(dry_mean <= 0, NA, dry_mean)
    ratio_r   <- wet_mean / dry_safe
    ratio_r   <- terra::ifel(ratio_r > 5, 5, ratio_r)
    names(ratio_r) <- "seasonal_risk_ratio"
    
    ratio_vals <- na.omit(terra::values(ratio_r, mat = FALSE))
    ratio_stats <- data.frame(
      wet_months_used = paste(month.name[wet_valid],  collapse=", "),
      dry_months_used = paste(month.name[dry_valid],  collapse=", "),
      ratio_min       = round(min(ratio_vals),    3),
      ratio_median    = round(median(ratio_vals), 3),
      ratio_mean      = round(mean(ratio_vals),   3),
      ratio_max       = round(max(ratio_vals),    3),
      pct_ratio_gt2   = round(mean(ratio_vals > 2, na.rm=TRUE)*100, 2),
      pct_ratio_gt3   = round(mean(ratio_vals > 3, na.rm=TRUE)*100, 2))
    write.csv(ratio_stats,
              file.path(dir_tables, "seasonal_ratio_statistics.csv"),
              row.names = FALSE)
    
    png(file.path(seasonal_dir, "seasonal_risk_ratio.png"),
        width = 10, height = 8, units = "in", res = 300)
    terra::plot(ratio_r, col = ratio_pal,
                main = sprintf("Seasonal Risk Ratio (Wet/Dry)\n%s",
                               primary_model),
                xlab = "Longitude", ylab = "Latitude",
                legend = "bottomright", mar = c(3.1,3.1,2.5,1.5))
    dev.off()
    cat(sprintf("Ratio map saved | median = %.2f\n",
                ratio_stats$ratio_median))
  }, error = function(e) {
    if (dev.cur() > 1L) dev.off()
    cat(sprintf("Ratio map failed: %s\n", e$message))
  })
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.12.7  PEAK RISK TIMING MAP
# ══════════════════════════════════════════════════════════════════════════════
if (length(primary_valid) > 0L) {
  tryCatch({
    peak_stack   <- terra::rast(monthly_maps[[primary_model]][primary_valid])
    peak_idx     <- terra::which.max(peak_stack)
    peak_month_r <- terra::classify(
      peak_idx,
      cbind(seq_along(primary_valid), primary_valid))
    names(peak_month_r) <- "peak_risk_month"
    
    png(file.path(seasonal_dir, "peak_risk_timing.png"),
        width = 10, height = 8, units = "in", res = 300)
    terra::plot(peak_month_r, col = peak_pal,
                main = "Month of Peak RVF Suitability",
                axes = FALSE, box = FALSE)
    dev.off()
    cat("Peak timing map saved.\n")
  }, error = function(e) {
    if (dev.cur() > 1L) dev.off()
    cat(sprintf("Peak timing failed: %s\n", e$message))
  })
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.12.8  DISTRICT ANOMALY EXTRACTION AND HEATMAPS
# ══════════════════════════════════════════════════════════════════════════════
anomaly_valid <- which(!sapply(anomaly_maps_list, is.null))

if (length(anomaly_valid) > 0L && has_dist_vect && has_ug_districts) {
  cat("\nExtracting district-level anomaly statistics...\n")
  anom_rec_list <- list()
  
  for (m in anomaly_valid) {
    anom_r <- anomaly_maps_list[[m]]
    if (is.null(anom_r)) next
    tryCatch({
      if (!terra::same.crs(anom_r, dist_vect))
        anom_r <- terra::project(anom_r, terra::crs(dist_vect))
      zs_anom  <- terra::zonal(anom_r, dist_vect, fun="mean", na.rm=TRUE)
      df <- data.frame(
        district     = uganda_districts$district_clean,
        subregion    = uganda_districts$subregion,
        region       = uganda_districts$region,
        month_num    = m,
        month_name   = month.name[m],
        mean_anomaly = round(zs_anom[[ncol(zs_anom)]], 4),
        stringsAsFactors = FALSE)
      anom_rec_list[[length(anom_rec_list)+1L]] <- df
    }, error = function(e)
      cat(sprintf("  Anomaly zonal %s failed: %s\n", month.name[m], e$message)))
  }
  
  if (length(anom_rec_list) > 0L) {
    dist_anomaly <- do.call(rbind, anom_rec_list)
    rownames(dist_anomaly) <- NULL
    write.csv(dist_anomaly,
              file.path(dir_tables, "district_anomaly_monthly.csv"),
              row.names = FALSE)
    cat(sprintf("district_anomaly_monthly.csv: %d records\n\n",
                nrow(dist_anomaly)))
    assign("dist_anomaly", dist_anomaly, envir = .GlobalEnv)
    
    # Subregional anomaly heatmaps
    cat("Creating subregional anomaly heatmaps...\n")
    anom_hm_pal  <- colorRampPalette(c(
      "#2166AC","#92C5DE","#FFFFFF","#F4A582","#B2182B"))(100)
    n_anom_hm    <- 0L
    
    for (sub in sort(unique(dist_anomaly$subregion))) {
      sub_data     <- dist_anomaly[dist_anomaly$subregion == sub, ]
      valid_data   <- sub_data[!is.na(sub_data$mean_anomaly), ]
      districts_in <- sort(unique(sub_data$district))
      png_path     <- file.path(anom_hm_dir,
                                sprintf("anomaly_heatmap_%s.png",
                                        gsub(" ","_", sub)))
      tryCatch({
        hm_mat <- matrix(NA_real_,
                         nrow = length(districts_in), ncol = 12L,
                         dimnames = list(districts_in, month.abb))
        for (i in seq_len(nrow(valid_data))) {
          d <- valid_data$district[i]; m_i <- valid_data$month_num[i]
          v <- valid_data$mean_anomaly[i]
          if (!is.na(d) && !is.na(m_i) && !is.na(v) &&
              m_i >= 1L && m_i <= 12L && d %in% districts_in)
            hm_mat[d, month.abb[m_i]] <- v
        }
        if (sum(!is.na(hm_mat)) == 0L) next
        max_abs <- max(abs(hm_mat), na.rm = TRUE)
        if (max_abs == 0) max_abs <- 0.01
        fig_h   <- max(4, length(districts_in) * 0.45)
        
        png(png_path, width = 14, height = fig_h, units = "in", res = 300)
        par(mar = c(5, 12, 4, 2))
        fields::image.plot(
          x           = 1:12,
          y           = seq_along(districts_in),
          z           = t(hm_mat),
          col         = anom_hm_pal,
          zlim        = c(-max_abs, max_abs),
          xlab        = "Month",
          ylab        = "",
          main        = sprintf("%s — Monthly Suitability Anomaly", sub),
          axes        = FALSE,
          legend.lab  = "Anomaly",
          legend.cex  = 0.85,
          legend.width = 1.2,
          axis.args   = list(cex.axis = 0.8))
        axis(1, at = 1:12, labels = month.abb, cex.axis = 0.9)
        axis(2, at = seq_along(districts_in), labels = districts_in,
             las = 2, cex.axis = 0.85)
        box()
        dev.off()
        n_anom_hm <- n_anom_hm + 1L
      }, error = function(e) {
        if (dev.cur() > 1L) dev.off()
        cat(sprintf("  %s anomaly heatmap failed: %s\n", sub, e$message))
      })
    }
    cat(sprintf("Anomaly heatmaps saved: %d subregions\n", n_anom_hm))
  }
} else {
  cat("District anomaly heatmaps skipped")
  if (length(anomaly_valid) == 0L) cat(" — no anomaly maps computed")
  else cat(" — dist_vect / uganda_districts not available")
  cat("\n")
}

# ── Runtime summary ───────────────────────────────────────────────────────────
cat(sprintf("\n── Section 2.12 output summary ─────────────────────────\n"))
cat(sprintf("  seasonal/monthly_anomaly_maps/ : %d anomaly maps\n",
            sum(!sapply(anomaly_maps_list, is.null))))
cat(sprintf("  seasonal/wet_season_mean.png   : %s\n",
            if (!is.null(wet_mean)) "saved" else "skipped"))
cat(sprintf("  seasonal/dry_season_mean.png   : %s\n",
            if (!is.null(dry_mean)) "saved" else "skipped"))
cat(sprintf("  seasonal/seasonal_risk_ratio.png\n"))
cat(sprintf("  seasonal/peak_risk_timing.png\n"))
cat(sprintf("  figures/national_seasonal_profile.png\n"))
cat(sprintf("  anomaly_heatmaps/ : subregional heatmaps\n"))
cat(sprintf("  tables/national_seasonal_data.csv\n"))
cat(sprintf("────────────────────────────────────────────────────────\n\n"))

.log("Section 2.12 complete — seasonal analysis")

cat("===================================================\n")
cat("SECTION 2.12 COMPLETE\n")
cat("Proceed to section_2_13_livestock_overlay.R\n")
cat("===================================================\n\n")







############################################
# SECTION 2.13 — LIVESTOCK AMPLIFICATION &
#                 HUMAN EXPOSURE OVERLAY  (v12)
#
# INDICES (standardised naming — LAPI throughout):
#   LAPIᵢ = Sᵢ × log(Rᵢ + 1)_norm          (Livestock Amplification Potential Index)
#   HEPIᵢ = LAPIᵢ × log(Pop_ruralᵢ + 1)_norm (Human Exposure Potential Index)
#
# v12 CHANGES (over v11) — priority-plot presentation, both panels:
#   a. Priority note moved OUT of the panel into the coloured subtitle (was an
#      in-panel annotate() obscured by the district labels).
#   b. District index legend recoloured GREEN → RED (low → high) via index_pal.
#   c. District dots drawn as filled points (shape 21) with a BLACK outline;
#      index now mapped to `fill` (not `colour`) so the outline shows.
#   d. District labels keep the existing ggrepel repel behaviour.
#
# v11 CHANGES (over v10):
#   1. DISTRICT-LEVEL index redefined as the PRODUCT OF DISTRICT MEANS, applied
#      identically ("uniform") to both panels:
#         LAPI_d = mean(suit_norm)_d × mean(rd_log_norm)_d
#         HEPI_d = LAPI_d × mean(p_log_norm)_d
#      This makes the iso-index contour y = k/x EXACT on both panels
#      (mean(S)×mean(R) is what the axes plot, so the product level-set is a
#      true hyperbola). Pixel-level rasters/maps are UNCHANGED.
#   2. PRIORITY districts = top 20% by district index (>= 80th-percentile
#      iso-index contour). The old fixed 0.6/0.3 rectangular quadrant classifier,
#      the dashed reference lines, and the four corner quadrant labels are REMOVED.
#   3. Points coloured by the district index (continuous risk_pal). A single
#      iso-index contour (y = k/x, clipped to panel) is drawn; the priority
#      region above it is lightly shaded; only top-20% districts are labelled.
#   4. q60_* threshold globals removed; k_lapi / k_hepi (contour levels) exported.
#
# MASKING POLICY:
#   WorldPop class 30 pixels → 0 (zero contact)
#   All other classes → full WorldPop value
#   Suitability and ruminant density NOT masked
############################################

cat("===================================================\n")
cat("SECTION 2.13 — LIVESTOCK AMPLIFICATION & HUMAN EXPOSURE\n")
cat("           OVERLAY ANALYSIS  (v11)\n")
cat("===================================================\n\n")

# ══════════════════════════════════════════════════════════════════════════════
# 0.  PACKAGE CHECKS
# ══════════════════════════════════════════════════════════════════════════════
needed_pkgs <- c("terra","ggplot2","fields","readxl",
                 "dplyr","png","grid")
for (pkg in needed_pkgs) {
  if (!requireNamespace(pkg, quietly = TRUE))
    stop(sprintf("Package '%s' required. Install: install.packages('%s')",
                 pkg, pkg))
}
has_ggrepel <- requireNamespace("ggrepel", quietly = TRUE)
ggrepel_halos <- has_ggrepel &&
  utils::packageVersion("ggrepel") >= package_version("0.9.2")

# ══════════════════════════════════════════════════════════════════════════════
# 1.  REQUIRED OBJECT CHECKS
# ══════════════════════════════════════════════════════════════════════════════
required_objects <- c("annual_maps","monthly_maps","ruminant_density",
                      "topography","WET_MONTHS","DRY_MONTHS",
                      "GLOBAL_SEED","dir_maps","dir_figures",
                      "dir_tables",".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Section 2.13 — missing:", paste(missing_obj, collapse=", ")))

has_dist_vect    <- exists("dist_vect")        && !is.null(dist_vect)
has_ug_districts <- exists("uganda_districts") && !is.null(uganda_districts)

cat(sprintf("dist_vect        : %s\n",
            if (has_dist_vect)    "found" else "MISSING — lake smoothing skipped"))
cat(sprintf("uganda_districts : %s\n",
            if (has_ug_districts) "found" else "MISSING — district outputs skipped"))

# National boundary (dissolved) — no internal gaps, so mask() makes no slivers
nat_boundary <- NULL
if (has_dist_vect) {
  nat_boundary <- tryCatch(
    terra::aggregate(dist_vect),
    error = function(e) {
      cat("  WARNING: could not build national boundary — using dist_vect\n")
      dist_vect
    })
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.  OUTPUT DIRECTORIES
# ══════════════════════════════════════════════════════════════════════════════
livestock_dir_out <- file.path(dir_maps,    "livestock_overlay")
human_dir_out     <- file.path(dir_maps,    "human_spillover")
vuln_hm_dir       <- file.path(dir_figures, "vulnerability_heatmaps")
spillover_hm_dir  <- file.path(dir_figures, "spillover_heatmaps")

for (d in c(livestock_dir_out, human_dir_out, vuln_hm_dir, spillover_hm_dir))
  if (!dir.exists(d)) dir.create(d, recursive = TRUE)

# ══════════════════════════════════════════════════════════════════════════════
# 2b. WATER-BODY MASK + UNIFORM MAP FONTS
# ══════════════════════════════════════════════════════════════════════════════
WATER_SHP <- "C:/personal/personal/QGIS/shapefiles uganda waterbodies/Ug_Waterbodies/Ug_Waterbodies.shp"
if (!exists("water_vect") || is.null(water_vect)) {
  water_vect <- tryCatch(terra::vect(WATER_SHP), error = function(e) NULL)
  if (is.null(water_vect))
    cat("  [WARN] water shapefile not loaded — maps will NOT mask water\n")
  else
    cat(sprintf("  Water mask loaded: %d features\n", nrow(water_vect)))
}

.mask_water <- function(r) {
  if (is.null(r) || is.null(water_vect)) return(r)
  wv <- tryCatch(
    if (!terra::same.crs(water_vect, r))
      terra::project(water_vect, terra::crs(r)) else water_vect,
    error = function(e) NULL)
  if (is.null(wv)) return(r)
  tryCatch(terra::mask(r, wv, inverse = TRUE), error = function(e) r)
}

# Zonal wrapper: masks water FIRST so district means are land-only
.zonal_mw <- function(x, z, ...) terra::zonal(.mask_water(x), z, ...)

MAP_CEX_MAIN <- 1.3    # map title
LEG_TICK_CEX <- 0.85   # legend tick labels
LEG_LAB_CEX  <- 1.00   # legend title

# ══════════════════════════════════════════════════════════════════════════════
# 3.  SHARED COLOUR PALETTE
# ══════════════════════════════════════════════════════════════════════════════
risk_pal <- colorRampPalette(
  c("#FFFFD4","#FED98E","#FE9929","#D95F0E","#993404"))(100)

heat_pal <- colorRampPalette(
  c("#FFFFD4","#FED98E","#FE9929","#D95F0E","#993404"))(100)

# ══════════════════════════════════════════════════════════════════════════════
# 4.  HELPER — gradient legend bar (RIGHT of map, FULL height, black text)
# ══════════════════════════════════════════════════════════════════════════════
.draw_legend_bar <- function(pal, zlim = c(0,1),
                             label = "Index", n_ticks = 5,
                             ref_rast,
                             tick_cex = LEG_TICK_CEX,
                             lab_cex  = LEG_LAB_CEX) {
  e     <- as.vector(terra::ext(ref_rast))
  x_rng <- e[2] - e[1]; y_rng <- e[4] - e[3]
  lx    <- e[2] + x_rng * 0.02                              # right of map
  ly    <- seq(e[3], e[4], length.out = length(pal) + 1L)   # full map height
  for (i in seq_along(pal))
    graphics::rect(lx, ly[i], lx + x_rng * 0.04, ly[i+1L],
                   col = pal[i], border = NA, xpd = TRUE)
  graphics::rect(lx, ly[1L], lx + x_rng * 0.04,
                 ly[length(pal)+1L],
                 border = "grey40", lwd = 0.6, xpd = TRUE)
  tick_v <- seq(zlim[1], zlim[2], length.out = n_ticks)
  tick_y <- seq(ly[1L], ly[length(ly)], length.out = n_ticks)
  for (i in seq_len(n_ticks))
    graphics::text(lx + x_rng * 0.047, tick_y[i],
                   sprintf("%.3f", tick_v[i]),
                   cex = tick_cex, col = "black", adj = 0, xpd = TRUE)
  graphics::text(lx + x_rng * 0.022, e[4] + y_rng * 0.03,
                 label, adj = 0.5, cex = lab_cex,
                 col = "black", xpd = TRUE, font = 2)
}

# ══════════════════════════════════════════════════════════════════════════════
# 5.  HELPER — render single risk map panel to a PNG file (WHITE background)
# ══════════════════════════════════════════════════════════════════════════════
.render_risk_panel <- function(rast_layer, pal, index_label,
                               title_text, out_path,
                               width_in = 11, height_in = 9,
                               alpha = 0.85, dark_bg = FALSE,
                               pct_lo = 0.02, pct_hi = 0.98) {
  
  bg_col <- if (dark_bg) "grey15" else "white"
  txt_col <- if (dark_bg) "white" else "black"
  
  rast_display <- .mask_water(rast_layer)
  
  vals <- terra::values(rast_display, mat = FALSE)
  vals <- vals[!is.na(vals) & is.finite(vals)]
  if (length(vals) == 0L) {
    cat(sprintf("    WARNING: %s has no valid pixels.\n", index_label))
    return(invisible(NULL))
  }
  disp_lo <- quantile(vals, pct_lo)
  disp_hi <- quantile(vals, pct_hi)
  if (disp_hi <= disp_lo) { disp_lo <- min(vals); disp_hi <- max(vals) }
  cat(sprintf("    %s pct stretch [%g-%g]: %.5f – %.5f\n",
              index_label, pct_lo*100, pct_hi*100, disp_lo, disp_hi))
  
  png(out_path, width = width_in, height = height_in, units = "in", res = 300)
  par(mar = c(2.5, 2.5, 3.5, 3.2), bg = bg_col)
  
  # Inverse polygon fills outside-Uganda with background colour
  inv_poly <- NULL
  if (!is.null(nat_boundary)) {
    inv_poly <- tryCatch({
      ext_poly <- terra::as.polygons(terra::ext(rast_display),
                                     crs = terra::crs(rast_display))
      terra::symdif(ext_poly, nat_boundary)
    }, error = function(e) NULL)
  }
  
  # Hillshade base
  hs_ok <- FALSE
  tryCatch({
    elev_r   <- topography[["elevation_m"]]
    if (!terra::same.crs(elev_r, rast_display))
      elev_r <- terra::project(elev_r, terra::crs(rast_display), method = "bilinear")
    elev_res <- terra::resample(elev_r, rast_display, method = "bilinear")
    slope_r  <- terra::terrain(elev_res, v = "slope",  unit = "radians")
    aspect_r <- terra::terrain(elev_res, v = "aspect", unit = "radians")
    hill_r   <- terra::shade(slope_r, aspect_r, angle = 35, direction = 315,
                             normalize = TRUE)
    terra::plot(hill_r,
                col    = grey(seq(0.15, 0.85, length.out = 100)),
                range  = c(0, 1), na.col = bg_col,
                legend = FALSE, axes = FALSE, box = FALSE,
                mar    = c(2.5, 2.5, 3.5, 3.2))
    terra::plot(rast_display, col = pal,
                range  = c(disp_lo, disp_hi), na.col = bg_col,
                alpha  = alpha, legend = FALSE, axes = FALSE, box = FALSE,
                add    = TRUE)
    hs_ok <- TRUE
  }, error = function(e)
    cat(sprintf("    Hillshade failed (%s) — direct plot\n", e$message)))
  
  if (!hs_ok) {
    terra::plot(rast_display, col = pal,
                range  = c(disp_lo, disp_hi), na.col = bg_col,
                legend = FALSE, axes = FALSE, box = FALSE,
                mar    = c(2.5, 2.5, 3.5, 3.2))
  }
  
  if (!is.null(inv_poly)) {
    tryCatch(terra::plot(inv_poly, col = bg_col, border = NA, add = TRUE),
             error = function(e) NULL)
  }
  
  if (has_dist_vect)
    terra::plot(dist_vect, border = "grey65", lwd = 0.35, col = NA, add = TRUE)
  
  if (!is.null(nat_boundary))
    terra::plot(nat_boundary, border = txt_col, lwd = 1.0, col = NA, add = TRUE)
  
  .draw_legend_bar(pal, zlim = c(0, 1), label = index_label,
                   ref_rast = rast_display)
  
  graphics::title(main = title_text, col.main = txt_col,
                  cex.main = MAP_CEX_MAIN, font.main = 2)
  dev.off()
  invisible(out_path)
}

# ══════════════════════════════════════════════════════════════════════════════
# 6.  HELPER — stitch two PNG files side by side
# ══════════════════════════════════════════════════════════════════════════════
.stitch_panels <- function(left_path, right_path, out_path,
                           title_left = "", title_right = "",
                           bg_col = "white") {
  if (!file.exists(left_path) || !file.exists(right_path)) {
    cat("  Stitch skipped — one or both panel files missing.\n")
    return(invisible(NULL))
  }
  img_l <- png::readPNG(left_path)
  img_r <- png::readPNG(right_path)
  h_l   <- nrow(img_l); w_l <- ncol(img_l)
  h_r   <- nrow(img_r); w_r <- ncol(img_r)
  target_h <- max(h_l, h_r)
  total_w  <- w_l + w_r
  
  png(out_path, width = total_w, height = target_h,
      units = "px", res = 300, bg = bg_col)
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(1, 2)))
  grid::pushViewport(grid::viewport(layout.pos.row = 1, layout.pos.col = 1))
  grid::grid.raster(img_l)
  grid::popViewport()
  grid::pushViewport(grid::viewport(layout.pos.row = 1, layout.pos.col = 2))
  grid::grid.raster(img_r)
  grid::popViewport()
  dev.off()
  invisible(out_path)
}

# ══════════════════════════════════════════════════════════════════════════════
# 7.  GET ENSEMBLE ANNUAL MEAN  (prefers unweighted canonical ensemble)
# ══════════════════════════════════════════════════════════════════════════════
annual_mean <- NULL
for (key in c("Ensemble","Ensemble_weighted")) {
  if (!is.null(annual_maps[[key]])) {
    annual_mean <- annual_maps[[key]]
    cat(sprintf("Annual mean source : %s\n", key)); break
  }
}
if (is.null(annual_mean))
  stop("annual_mean not found. Run Section 2.10 first.")

cat(sprintf("Annual mean grid   : %d x %d pixels\n\n",
            terra::nrow(annual_mean), terra::ncol(annual_mean)))

primary_model <- if ("Ensemble" %in% names(monthly_maps))
  "Ensemble" else if ("Ensemble_weighted" %in% names(monthly_maps))
    "Ensemble_weighted" else NULL
if (is.null(primary_model))
  warning("No Ensemble in monthly_maps — monthly outputs skipped.")

# ══════════════════════════════════════════════════════════════════════════════
# 8.  ALIGN & LOG-NORMALISE RUMINANT DENSITY  — log(Rᵢ + 1)_norm
# ══════════════════════════════════════════════════════════════════════════════
cat("── Aligning ruminant density ────────────────────────────\n")
rd_aligned <- tryCatch({
  r <- ruminant_density
  if (!terra::same.crs(r, annual_mean))
    r <- terra::project(r, terra::crs(annual_mean), method = "bilinear")
  terra::resample(r, annual_mean, method = "bilinear")
}, error = function(e)
  stop(sprintf("Livestock alignment failed: %s", e$message)))
names(rd_aligned) <- "ruminant_density"

rd_vals_raw <- terra::values(rd_aligned, mat = FALSE)
cat(sprintf("  Raw range : %.2f – %.2f head/km²\n",
            min(rd_vals_raw, na.rm = TRUE), max(rd_vals_raw, na.rm = TRUE)))

rd_log      <- log1p(rd_aligned)
rd_log_max  <- max(terra::values(rd_log, mat = FALSE), na.rm = TRUE)
rd_log_norm <- if (rd_log_max > 0) rd_log / rd_log_max else rd_log
names(rd_log_norm) <- "rd_log_norm"
rd_log_norm <- terra::cover(rd_log_norm, terra::setValues(rd_log_norm, 0))
cat(sprintf("  log(x+1) norm range : %.4f – %.4f\n\n",
            min(terra::values(rd_log_norm, na.rm = TRUE), na.rm = TRUE),
            max(terra::values(rd_log_norm, na.rm = TRUE), na.rm = TRUE)))

# ══════════════════════════════════════════════════════════════════════════════
# 9.  LOAD / DOWNLOAD WorldPop Uganda 2020
# ══════════════════════════════════════════════════════════════════════════════
cat("── Loading WorldPop Uganda 2020 ─────────────────────────\n")
worldpop_ok  <- FALSE
worldpop_raw <- NULL

wp_save_path <- file.path(dir_maps, "human_spillover",
                          "worldpop_uganda_2020_1km.tif")
wp_candidates <- unique(c(
  wp_save_path,
  list.files(file.path(dir_maps, "human_spillover"),
             pattern = "(?i)(worldpop|uga_ppp).*\\.tif$",
             full.names = TRUE, recursive = FALSE)))
wp_candidates <- wp_candidates[file.exists(wp_candidates)]

if (length(wp_candidates) > 0L) {
  tryCatch({
    wp_local     <- terra::rast(wp_candidates[1L])
    worldpop_raw <- terra::resample(wp_local, annual_mean, method = "bilinear")
    worldpop_raw <- max(worldpop_raw, 0)
    worldpop_ok  <- TRUE
    cat(sprintf("  Local file : %s\n", wp_candidates[1L]))
    cat(sprintf("  Range : %.1f – %.1f persons/km²\n",
                min(terra::values(worldpop_raw, mat=FALSE), na.rm=TRUE),
                max(terra::values(worldpop_raw, mat=FALSE), na.rm=TRUE)))
  }, error = function(e)
    cat(sprintf("  Local load failed: %s\n", e$message)))
}

if (!worldpop_ok) {
  cat("  Downloading WorldPop...\n")
  wp_url <- paste0(
    "https://data.worldpop.org/GIS/Population/",
    "Global_2000_2020_1km/2020/UGA/uga_ppp_2020_1km_Aggregated.tif")
  tryCatch({
    download.file(wp_url, destfile = wp_save_path, mode = "wb", quiet = FALSE)
    if (!file.exists(wp_save_path) || file.size(wp_save_path) < 1e5)
      stop("File missing or too small.")
    wp_dl        <- terra::rast(wp_save_path)
    worldpop_raw <- terra::resample(wp_dl, annual_mean, method = "bilinear")
    worldpop_raw <- max(worldpop_raw, 0)
    worldpop_ok  <- TRUE
    cat(sprintf("  Downloaded : %d x %d pixels\n",
                terra::nrow(worldpop_raw), terra::ncol(worldpop_raw)))
  }, error = function(e)
    cat(sprintf("  Download failed: %s\n  Stage 2 skipped.\n", e$message)))
}

cat(if (worldpop_ok) "  WorldPop ready.\n\n"
    else "  Stage 1 will complete. Stage 2 needs WorldPop.\n\n")

# ══════════════════════════════════════════════════════════════════════════════
# 10. DOWNLOAD GHS-SMOD 2020
# ══════════════════════════════════════════════════════════════════════════════
cat("── GHS-SMOD 2020 ───────────────────────────────────────\n")
smod_path <- file.path(dir_maps, "human_spillover", "GHS_SMOD_Uganda.tif")

if (!file.exists(smod_path)) {
  smod_url <- paste0(
    "https://jeodpp.jrc.ec.europa.eu/ftp/jrc-opendata/GHSL/",
    "GHS_SMOD_GLOBE_R2023A/",
    "GHS_SMOD_E2020_GLOBE_R2023A_54009_1000/V1-0/",
    "GHS_SMOD_E2020_GLOBE_R2023A_54009_1000_V1_0.zip")
  zip_path <- file.path(dir_maps, "human_spillover", "GHS_SMOD.zip")
  tryCatch({
    download.file(smod_url, destfile = zip_path, mode = "wb", quiet = FALSE)
    unzip(zip_path, exdir = file.path(dir_maps, "human_spillover","GHS_SMOD_raw"))
    tif_found <- list.files(
      file.path(dir_maps, "human_spillover","GHS_SMOD_raw"),
      pattern = "\\.tif$", full.names = TRUE, recursive = TRUE)[1L]
    if (is.na(tif_found)) stop("No .tif in GHS-SMOD zip.")
    smod_full <- terra::rast(tif_found)
    uga_ext   <- terra::project(terra::ext(annual_mean),
                                from = terra::crs(annual_mean),
                                to   = terra::crs(smod_full))
    terra::writeRaster(terra::crop(smod_full, uga_ext), smod_path, overwrite = TRUE)
    cat(sprintf("  Saved: %s\n", smod_path))
    unlink(zip_path)
  }, error = function(e)
    cat(sprintf("  Download failed: %s\n", e$message)))
} else {
  cat(sprintf("  Exists: %s\n", smod_path))
}
smod_ok <- file.exists(smod_path)

# ══════════════════════════════════════════════════════════════════════════════
# 11. BUILD CLASS-30 ZERO MASK FOR WORLDPOP
# ══════════════════════════════════════════════════════════════════════════════
urban30_mask <- NULL

if (smod_ok) {
  cat("── Building class-30 zero mask ─────────────────────────\n")
  tryCatch({
    smod_r <- terra::rast(smod_path)
    if (!terra::same.crs(smod_r, annual_mean))
      smod_r <- terra::project(smod_r, terra::crs(annual_mean), method = "near")
    smod_r <- terra::resample(smod_r, annual_mean, method = "near")
    
    smod_clean <- terra::ifel(smod_r > 100, NA_real_, smod_r)
    smod_clean <- terra::subst(smod_clean, NA, 11L)
    
    freq_clean <- terra::freq(smod_clean)
    class_lbl  <- c("1"="Uninhabited","10"="Dispersed Rural",
                    "11"="Very Low Density Rural","12"="Low Density Rural",
                    "13"="Rural Cluster","21"="Suburban/Peri-Urban",
                    "22"="Semi-Dense Urban Cluster",
                    "23"="Dense Urban Cluster [RETAINED]",
                    "30"="Urban Centre [ZEROED in WorldPop]")
    cat("  GHS-SMOD classes after sentinel removal:\n")
    for (i in seq_len(nrow(freq_clean))) {
      v   <- as.character(freq_clean$value[i])
      lbl <- if (!is.na(v) && v %in% names(class_lbl)) class_lbl[v] else "Unknown"
      cat(sprintf("    Class %2s %-38s : %d px\n", v, lbl, freq_clean$count[i]))
    }
    
    urban30_mask <- terra::ifel(smod_clean == 30L, 0.0, 1.0)
    names(urban30_mask) <- "urban30_mask"
    
    n_zero <- sum(terra::values(urban30_mask, mat=FALSE) == 0, na.rm = TRUE)
    n_one  <- sum(terra::values(urban30_mask, mat=FALSE) == 1, na.rm = TRUE)
    cat(sprintf("\n  Class 30 pixels → 0 : %d (%.2f%%)\n",
                n_zero, n_zero/(n_zero+n_one)*100))
    cat(sprintf("  All other pixels → 1 : %d (%.2f%%)\n\n",
                n_one, n_one/(n_zero+n_one)*100))
    
    if (n_one == 0L) {
      cat("  ERROR: mask has zero retained pixels — discarded.\n\n")
      urban30_mask <- NULL; smod_ok <- FALSE
    }
  }, error = function(e) {
    cat(sprintf("  Mask build failed: %s\n", e$message))
    urban30_mask <<- NULL; smod_ok <<- FALSE
  })
} else {
  cat("  GHS-SMOD unavailable — WorldPop used unmasked.\n\n")
}

# ══════════════════════════════════════════════════════════════════════════════
# 12. LOAD NLC 2021 DISTRICT CONTACT FRACTIONS
# ══════════════════════════════════════════════════════════════════════════════
cat("── Loading NLC 2021 livestock contact fractions ────────\n")
nlc_path <- paste0("C:/Users/ehasa/OneDrive/Documents/",
                   "sdm manuscript/livestock proportion.xlsx")
nlc_ok         <- FALSE
f_contact_rast <- NULL

if (file.exists(nlc_path) && has_dist_vect && has_ug_districts) {
  tryCatch({
    nlc_raw           <- readxl::read_excel(nlc_path)
    colnames(nlc_raw) <- trimws(tolower(colnames(nlc_raw)))
    if (!"proportion" %in% colnames(nlc_raw)) stop("Column 'proportion' missing.")
    if (!"district"   %in% colnames(nlc_raw)) stop("Column 'district' missing.")
    
    nlc <- data.frame(
      district_lc = trimws(tolower(nlc_raw$district)),
      f_contact   = as.numeric(nlc_raw$proportion),
      stringsAsFactors = FALSE)
    nlc <- nlc[!is.na(nlc$f_contact) & !is.na(nlc$district_lc), ]
    cat(sprintf("  NLC districts : %d\n", nrow(nlc)))
    
    dist_df <- data.frame(
      idx         = seq_len(nrow(uganda_districts)),
      district_lc = trimws(tolower(uganda_districts$district_clean)),
      stringsAsFactors = FALSE)
    dist_df <- merge(dist_df, nlc, by = "district_lc", all.x = TRUE)
    
    n_na_nlc <- sum(is.na(dist_df$f_contact))
    if (n_na_nlc > 0L) {
      nat_mean_f <- mean(nlc$f_contact, na.rm = TRUE)
      dist_df$f_contact[is.na(dist_df$f_contact)] <- nat_mean_f
      cat(sprintf("  %d unmatched → national mean %.4f\n", n_na_nlc, nat_mean_f))
    } else cat("  All districts matched.\n")
    
    dist_df        <- dist_df[order(dist_df$idx), ]
    f_contact_rast <- terra::rasterize(dist_vect, annual_mean,
                                       field = dist_df$f_contact)
    names(f_contact_rast) <- "f_contact"
    fc_r <- range(terra::values(f_contact_rast, mat=FALSE), na.rm=TRUE)
    cat(sprintf("  f_contact range : %.4f – %.4f\n\n", fc_r[1], fc_r[2]))
    nlc_ok <- TRUE
  }, error = function(e)
    cat(sprintf("  NLC failed: %s\n", e$message)))
} else {
  cat("  NLC unavailable — unweighted population used.\n\n")
}

# ══════════════════════════════════════════════════════════════════════════════
# 13. BUILD P_CONTACT LAYER
#     P_contact = WorldPop × urban30_mask × f_NLC_district
#     p_log_norm = log1p(P_contact) / p95(log1p(P_contact))
# ══════════════════════════════════════════════════════════════════════════════
p_contact    <- NULL
p_log_norm   <- NULL
p_contact_ok <- FALSE

cat("── Building P_contact layer ────────────────────────────\n")

if (!worldpop_ok) {
  cat("  SKIPPED — WorldPop unavailable.\n\n")
} else {
  tryCatch({
    wp_aligned <- worldpop_raw
    if (!terra::same.crs(wp_aligned, annual_mean))
      wp_aligned <- terra::project(wp_aligned, terra::crs(annual_mean),
                                   method = "bilinear")
    wp_aligned <- terra::resample(wp_aligned, annual_mean, method = "bilinear")
    wp_aligned <- max(wp_aligned, 0)
    names(wp_aligned) <- "worldpop"
    
    if (!is.null(urban30_mask)) {
      wp_masked <- wp_aligned * urban30_mask
      n_zeroed  <- sum(terra::values(wp_masked,  mat=FALSE) == 0, na.rm=TRUE) -
        sum(terra::values(wp_aligned, mat=FALSE) == 0, na.rm=TRUE)
      cat(sprintf("  Class 30 pixels zeroed in WorldPop : %d\n", n_zeroed))
      cat("  [All other pixels retain full WorldPop value]\n")
    } else {
      wp_masked <- wp_aligned
      cat("  No mask — full WorldPop used.\n")
    }
    
    p_contact <- wp_masked
    
    if (nlc_ok && !is.null(f_contact_rast)) {
      fc_al     <- terra::resample(f_contact_rast, p_contact, method = "near")
      p_contact <- p_contact * fc_al
      cat("  NLC contact fractions applied.\n")
    } else {
      cat("  NLC unavailable — masked population only.\n")
    }
    
    pc_v <- terra::values(p_contact, mat=FALSE)
    pc_v <- pc_v[!is.na(pc_v) & is.finite(pc_v)]
    cat(sprintf("  P_contact pixels  : %d\n", length(pc_v)))
    cat(sprintf("  P_contact range   : %.2f – %.2f\n", min(pc_v), max(pc_v)))
    if (length(pc_v) == 0 || max(pc_v) == 0) stop("P_contact empty or all zero.")
    
    p_log      <- log1p(p_contact)
    p_log_p95  <- quantile(terra::values(p_log, mat=FALSE), 0.95, na.rm=TRUE)
    p_log_norm <- if (p_log_p95 > 0)
      terra::clamp(p_log / p_log_p95, lower=0, upper=1) else p_log
    names(p_log_norm) <- "p_contact_log_norm"
    cat(sprintf("  p_log 95th pct used for norm : %.5f\n", p_log_p95))
    p_log_norm <- terra::cover(p_log_norm, terra::setValues(p_log_norm, 0))
    
    pln_v <- terra::values(p_log_norm, mat=FALSE)
    cat(sprintf("  p_log_norm range  : %.5f – %.5f\n",
                min(pln_v, na.rm=TRUE), max(pln_v, na.rm=TRUE)))
    cat(sprintf("  p_log_norm 50pct  : %.5f\n", quantile(pln_v, 0.50, na.rm=TRUE)))
    cat(sprintf("  p_log_norm 90pct  : %.5f\n", quantile(pln_v, 0.90, na.rm=TRUE)))
    cat(sprintf("  p_log_norm pixels : %d\n\n", sum(!is.na(pln_v))))
    
    terra::writeRaster(p_contact,
                       file.path(human_dir_out, "p_contact_raw.tif"),
                       overwrite = TRUE)
    terra::writeRaster(p_log_norm,
                       file.path(human_dir_out, "p_contact_log_norm.tif"),
                       overwrite = TRUE)
    p_contact_ok <- TRUE
  }, error = function(e)
    cat(sprintf("  P_contact failed: %s\n  Stage 2 skipped.\n\n", e$message)))
}

# Fallback
if (!p_contact_ok && worldpop_ok) {
  cat("  Fallback: unweighted WorldPop.\n")
  tryCatch({
    wp_fb <- max(worldpop_raw, 0)
    if (!terra::same.crs(wp_fb, annual_mean))
      wp_fb <- terra::project(wp_fb, terra::crs(annual_mean), method = "bilinear")
    wp_fb      <- terra::resample(wp_fb, annual_mean, method="bilinear")
    p_log_fb   <- log1p(wp_fb)
    p_lmax     <- max(terra::values(p_log_fb, mat=FALSE), na.rm=TRUE)
    p_log_norm <- if (p_lmax > 0) p_log_fb/p_lmax else p_log_fb
    names(p_log_norm) <- "p_contact_log_norm"
    p_contact    <- wp_fb
    p_contact_ok <- TRUE
    cat("  Fallback P_contact ready.\n\n")
  }, error = function(e) {
    cat(sprintf("  Fallback failed: %s\n\n", e$message))
    worldpop_ok <<- FALSE
  })
}

# ══════════════════════════════════════════════════════════════════════════════
# 14. STAGE 1 — LIVESTOCK AMPLIFICATION POTENTIAL INDEX (LAPI)
#     LAPIᵢ = Sᵢ × log(Rᵢ + 1)_norm
# ══════════════════════════════════════════════════════════════════════════════
cat("══════════════════════════════════════════════════════════\n")
cat("STAGE 1 — LIVESTOCK AMPLIFICATION POTENTIAL INDEX (LAPI)\n")
cat("   LAPIᵢ = Sᵢ × log(Rᵢ + 1)_norm\n")
cat("══════════════════════════════════════════════════════════\n\n")

suit_max  <- max(terra::values(annual_mean, mat=FALSE), na.rm=TRUE)
suit_norm <- if (suit_max > 0) annual_mean / suit_max else annual_mean
names(suit_norm) <- "suit_norm"
suit_norm <- terra::cover(suit_norm, terra::setValues(suit_norm, 0))
cat("  No suitability masking — urban LAPI suppression via GLW4.\n")

lapi_raw        <- suit_norm * rd_log_norm
names(lapi_raw) <- "livestock_amplification_potential_index_raw"

lapi_max    <- max(terra::values(lapi_raw, mat=FALSE), na.rm=TRUE)
lapi_annual <- if (lapi_max > 0) lapi_raw / lapi_max else lapi_raw
names(lapi_annual) <- "livestock_amplification_potential_index"
cat(sprintf("  LAPI raw max (pre-norm)  : %.5f\n", lapi_max))

lapi_v <- terra::values(lapi_annual, mat=FALSE)
cat(sprintf("  LAPI norm range : %.5f – %.5f\n",
            min(lapi_v, na.rm=TRUE), max(lapi_v, na.rm=TRUE)))
cat(sprintf("  LAPI 50pct      : %.5f\n", quantile(lapi_v, 0.50, na.rm=TRUE)))
cat(sprintf("  LAPI 90pct      : %.5f\n\n", quantile(lapi_v, 0.90, na.rm=TRUE)))

terra::writeRaster(lapi_annual,
                   file.path(livestock_dir_out, "LAPI_annual.tif"),
                   overwrite = TRUE)

# ══════════════════════════════════════════════════════════════════════════════
# 2.13.1  LAPI ANNUAL MAP
# ══════════════════════════════════════════════════════════════════════════════
cat("── 2.13.1  LAPI annual map ───────────────────────────────\n")
lapi_map_path <- file.path(livestock_dir_out, "LAPI_annual_map.png")
tryCatch(
  .render_risk_panel(lapi_annual, risk_pal, "LAPI", " ", lapi_map_path),
  error = function(e) {
    if (dev.cur() > 1L) dev.off()
    cat(sprintf("  LAPI annual map failed: %s\n", e$message))
  })
cat("  LAPI annual map saved.\n")

# ══════════════════════════════════════════════════════════════════════════════
# 2.13.2  LAPI HIGH-CONFIDENCE ZONES (80th percentile)
# ══════════════════════════════════════════════════════════════════════════════
cat("── 2.13.2  LAPI high-confidence zones ────────────────────\n")
high_lapi     <- NULL
suit_p80_lapi <- NA_real_
rd_p80_lapi   <- NA_real_
n_high        <- 0L

tryCatch({
  suit_vals <- terra::values(annual_mean, mat=FALSE)
  rd_vals   <- terra::values(rd_aligned,  mat=FALSE)
  suit_p80  <- quantile(suit_vals, 0.80, na.rm=TRUE)
  rd_p80    <- quantile(rd_vals,   0.80, na.rm=TRUE)
  
  high_lapi <- terra::ifel(
    annual_mean >= suit_p80 & rd_aligned >= rd_p80, 1L, 0L)
  names(high_lapi) <- "high_lapi_zone"
  n_high <- sum(terra::values(high_lapi, mat=FALSE)==1L, na.rm=TRUE)
  n_tot  <- sum(!is.na(suit_vals))
  cat(sprintf("  High-LAPI pixels : %d (%.1f%%)\n\n", n_high, n_high/n_tot*100))
  
  terra::writeRaster(high_lapi,
                     file.path(livestock_dir_out,"LAPI_high_risk_zones.tif"),
                     overwrite=TRUE)
  
  hr_plot <- if (!is.null(nat_boundary))
    tryCatch(terra::mask(high_lapi, nat_boundary),
             error=function(e) high_lapi) else high_lapi
  
  png(file.path(livestock_dir_out,"LAPI_high_risk_zones.png"),
      width=11, height=9, units="in", res=300)
  par(mar=c(3.5,3.5,3,1), bg="white")
  terra::plot(hr_plot, col=c("grey85","#BD0026"),
              main="", legend=FALSE, axes=FALSE, box=FALSE)
  if (has_dist_vect) {
    terra::plot(dist_vect, border="grey65", lwd=0.35, col=NA, add=TRUE)
    if (!is.null(nat_boundary))
      terra::plot(nat_boundary, border="black", lwd=1, col=NA, add=TRUE)
  }
  graphics::title(
    main=sprintf("High-LAPI Zones\nSuit ≥ %.2f & LS ≥ %.0f head/km²",
                 suit_p80, rd_p80),
    col.main="black", cex.main=1.0, font.main=2)
  graphics::legend("bottomright",
                   legend=c("Below threshold","High-LAPI zone"),
                   fill=c("grey85","#BD0026"),
                   bty="n", cex=0.85, text.col="black")
  dev.off()
  cat("  High-LAPI zones map saved.\n")
  suit_p80_lapi <- suit_p80; rd_p80_lapi <- rd_p80
  assign("high_lapi",     high_lapi,     envir=.GlobalEnv)
  assign("suit_p80_lapi", suit_p80_lapi, envir=.GlobalEnv)
  assign("rd_p80_lapi",   rd_p80_lapi,   envir=.GlobalEnv)
}, error = function(e) {
  if (dev.cur()>1L) dev.off()
  cat(sprintf("  High-LAPI zones failed: %s\n", e$message))
})

# ══════════════════════════════════════════════════════════════════════════════
# 2.13.3  LAPI SPATIAL CORRELATION
# ══════════════════════════════════════════════════════════════════════════════
cat("── 2.13.3  LAPI spatial correlation ─────────────────────\n")
tryCatch({
  suit_v <- terra::values(annual_mean, mat=FALSE)
  rd_v   <- terra::values(rd_aligned,  mat=FALSE)
  ok_lr  <- !is.na(suit_v) & !is.na(rd_v)
  cp <- cor(suit_v[ok_lr], rd_v[ok_lr], method="pearson")
  cs <- cor(suit_v[ok_lr], rd_v[ok_lr], method="spearman")
  cat(sprintf("  Pearson r = %.4f | Spearman ρ = %.4f\n\n", cp, cs))
  write.csv(data.frame(
    metric=c("Pearson_r","Spearman_rho"),
    value =round(c(cp,cs),4), n_pixels=sum(ok_lr)),
    file.path(dir_tables,"LAPI_suitability_correlation.csv"),
    row.names=FALSE)
}, error=function(e) cat(sprintf("  LAPI correlation failed: %s\n", e$message)))

# ══════════════════════════════════════════════════════════════════════════════
# PRIORITY-PLOT FONT + REPEL + ISO-INDEX CONSTANTS
# (shared by 2.13.4 LAPI & 2.13.13 HEPI — UNIFORM methodology)
# ══════════════════════════════════════════════════════════════════════════════
LBL_DISTRICT  <- 12
LBL_QUADRANT  <- 6.5
AXIS_TITLE_SZ <- 22
AXIS_TEXT_SZ  <- 20
PT_SIZE       <- 5.5
SUBTITLE_SZ   <- 14
CAPTION_SZ    <- 13
LEG_TEXT_SZ   <- 14
LEG_TITLE_SZ  <- 16

REPEL_BOX_PAD    <- 1.0
REPEL_PT_PAD     <- 0.6
REPEL_FORCE      <- 5
REPEL_FORCE_PULL <- 0.5

# Priority definition + iso-index contour styling
PRIORITY_PCTL <- 0.80          # top 20% of districts by district index
CONTOUR_COL   <- "#111111"     # iso-index contour line colour
PRIORITY_FILL <- "#BD0026"     # priority-region shading colour

# District-index legend ramp: GREEN (low) → RED (high)
index_pal <- colorRampPalette(
  c("#1A9850","#91CF60","#D9EF8B","#FEE08B","#FC8D59","#D73027"))(100)

# Iso-index curve  y = k / x  (constant product), clipped to panel [0,x_hi]x[0,y_hi]
.iso_line_df <- function(k, x_hi, y_hi, n = 400) {
  if (!is.finite(k) || k <= 0) return(data.frame(x = numeric(0), y = numeric(0)))
  x_lo <- max(k / y_hi, 1e-6)
  if (x_lo >= x_hi) return(data.frame(x = numeric(0), y = numeric(0)))
  xs <- seq(x_lo, x_hi, length.out = n)
  data.frame(x = xs, y = pmin(k / xs, y_hi))
}

# Priority region ribbon: y >= k/x (above the curve), clamped to panel
.iso_ribbon_df <- function(k, x_hi, y_hi, n = 400) {
  if (!is.finite(k) || k <= 0)
    return(data.frame(x = c(1e-6, x_hi), ymin = c(0, 0), ymax = c(y_hi, y_hi)))
  xs   <- seq(1e-6, x_hi, length.out = n)
  ymin <- pmin(pmax(k / xs, 0), y_hi)
  data.frame(x = xs, ymin = ymin, ymax = y_hi)
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.13.4  LAPI DISTRICT PRIORITY PLOT
#   District index = product of district means:
#     LAPI_d = mean(suit_norm)_d × mean(rd_log_norm)_d
#   Priority set  = top 20% of districts (>= 80th-percentile iso-index contour)
#   Axes: x = mean log-norm ruminant density, y = mean suitability (normalised)
# ══════════════════════════════════════════════════════════════════════════════
if (has_dist_vect && has_ug_districts) {
  cat("── 2.13.4  LAPI district priority (80th-pctl iso-index) ──\n")
  tryCatch({
    zs_suit <- .zonal_mw(suit_norm,   dist_vect, fun="mean", na.rm=TRUE)
    zs_rd   <- .zonal_mw(rd_log_norm, dist_vect, fun="mean", na.rm=TRUE)
    
    quad_lapi <- data.frame(
      district  = uganda_districts$district_clean,
      subregion = uganda_districts$subregion,
      mean_suit = round(zs_suit[[ncol(zs_suit)]], 4),
      mean_ls   = round(zs_rd[[ncol(zs_rd)]],     4),
      stringsAsFactors = FALSE)
    
    # District LAPI = PRODUCT OF DISTRICT MEANS
    quad_lapi$mean_lapi <- round(quad_lapi$mean_suit * quad_lapi$mean_ls, 4)
    
    quad_lapi_plot <- quad_lapi[
      !grepl("kampala", tolower(quad_lapi$district), fixed=TRUE) &
        !is.na(quad_lapi$mean_lapi), ]
    cat(sprintf("  Districts after Kampala / all-water removal : %d\n",
                nrow(quad_lapi_plot)))
    
    # 80th-percentile iso-index level (top 20%)
    k_lapi <- as.numeric(quantile(quad_lapi_plot$mean_lapi,
                                  PRIORITY_PCTL, na.rm=TRUE))
    cat(sprintf("  Iso-index contour level k (80th pctl) : %.5f\n", k_lapi))
    
    quad_lapi_plot$priority <- quad_lapi_plot$mean_lapi >= k_lapi
    quad_lapi$priority <- NA
    quad_lapi$priority[
      !grepl("kampala", tolower(quad_lapi$district), fixed=TRUE) &
        !is.na(quad_lapi$mean_lapi)] <- quad_lapi_plot$priority
    
    n_pri <- sum(quad_lapi_plot$priority, na.rm=TRUE)
    cat(sprintf("  Priority districts (top 20%%) : %d / %d\n\n",
                n_pri, nrow(quad_lapi_plot)))
    
    label_lapi       <- quad_lapi_plot[quad_lapi_plot$priority %in% TRUE, ]
    label_lapi$lbl_x <- label_lapi$mean_ls
    label_lapi$lbl_y <- label_lapi$mean_suit
    
    x_max <- max(quad_lapi_plot$mean_ls,   na.rm=TRUE) * 1.10
    y_max <- max(quad_lapi_plot$mean_suit, na.rm=TRUE) * 1.06
    
    iso_line   <- .iso_line_df(k_lapi,   x_max, y_max)
    iso_ribbon <- .iso_ribbon_df(k_lapi, x_max, y_max)
    
    p_quad_lapi <- ggplot2::ggplot(
      quad_lapi_plot,
      ggplot2::aes(x = mean_ls, y = mean_suit)) +
      ggplot2::geom_ribbon(
        data = iso_ribbon, inherit.aes = FALSE,
        ggplot2::aes(x = x, ymin = ymin, ymax = ymax),
        fill = PRIORITY_FILL, alpha = 0.08) +
      ggplot2::geom_line(
        data = iso_line, inherit.aes = FALSE,
        ggplot2::aes(x = x, y = y),
        colour = CONTOUR_COL, linewidth = 0.8) +
      ggplot2::geom_point(
        ggplot2::aes(fill = mean_lapi),
        shape = 21, size = PT_SIZE, stroke = 0.5,
        colour = "black", alpha = 0.95) +
      ggplot2::scale_fill_gradientn(
        colours = index_pal, name = "District\nLAPI") +
      ggplot2::expand_limits(x = x_max, y = y_max) +
      ggplot2::coord_cartesian(clip = "off") +
      ggplot2::labs(
        title = " ",
        subtitle = sprintf(
          "Priority districts: top 20%% by district LAPI (iso-index contour, LAPI \u2265 %.3f)",
          k_lapi),
        x = "Mean log-norm ruminant density  [mean log(R+1)_norm]",
        y = "Mean suitability  [mean S_norm]",
        caption = " ") +
      ggplot2::theme_minimal(base_size = AXIS_TEXT_SZ) +
      ggplot2::theme(
        legend.position   = "right",
        legend.key.height = ggplot2::unit(1.4, "cm"),
        legend.text       = ggplot2::element_text(size = LEG_TEXT_SZ),
        legend.title      = ggplot2::element_text(size = LEG_TITLE_SZ, face="bold"),
        plot.title        = ggplot2::element_text(face="bold", size=AXIS_TITLE_SZ),
        plot.subtitle     = ggplot2::element_text(size = SUBTITLE_SZ + 4,
                                                  colour = "#7A0177", face = "bold"),
        axis.title        = ggplot2::element_text(size = AXIS_TITLE_SZ),
        axis.text         = ggplot2::element_text(size = AXIS_TEXT_SZ),
        panel.grid.minor  = ggplot2::element_blank(),
        plot.caption      = ggplot2::element_text(size = CAPTION_SZ, colour="grey50"),
        plot.margin       = ggplot2::margin(15, 25, 15, 15))
    
    if (nrow(label_lapi) > 0L) {
      if (has_ggrepel) {
        repel_args <- list(
          data          = label_lapi,
          mapping       = ggplot2::aes(x=lbl_x, y=lbl_y, label=district),
          inherit.aes   = FALSE, size = LBL_DISTRICT, colour = "grey10",
          max.overlaps  = Inf, box.padding = REPEL_BOX_PAD,
          point.padding = REPEL_PT_PAD, segment.size = 0.3,
          segment.color = "grey50", min.segment.length = 0.15,
          force = REPEL_FORCE, force_pull = REPEL_FORCE_PULL,
          direction = "both", seed = 42L)
        if (ggrepel_halos) { repel_args$bg.colour <- "white"; repel_args$bg.r <- 0.15 }
        p_quad_lapi <- p_quad_lapi + do.call(ggrepel::geom_text_repel, repel_args)
      } else {
        p_quad_lapi <- p_quad_lapi +
          ggplot2::geom_text(
            data = label_lapi,
            mapping = ggplot2::aes(x=lbl_x, y=lbl_y, label=district),
            inherit.aes=FALSE, size=LBL_DISTRICT, colour="grey10", hjust=-0.08)
      }
    }
    
    ggplot2::ggsave(
      file.path(dir_figures,"LAPI_district_quadrant.png"),
      p_quad_lapi, width=20, height=16, dpi=300, bg="white")
    write.csv(quad_lapi,
              file.path(dir_tables,"LAPI_district_quadrant.csv"),
              row.names=FALSE)
    assign("quad_lapi", quad_lapi, envir=.GlobalEnv)
    assign("k_lapi",    k_lapi,    envir=.GlobalEnv)
    cat(sprintf("  LAPI priority plot saved — %d districts labelled.\n\n",
                nrow(label_lapi)))
  }, error=function(e)
    cat(sprintf("  LAPI priority plot failed: %s\n", e$message)))
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.13.5  LAPI MONTHLY RASTERS
# ══════════════════════════════════════════════════════════════════════════════
cat("── 2.13.5  LAPI monthly rasters ─────────────────────────\n")
lapi_monthly_list <- vector("list",12L)
if (!is.null(primary_model)) {
  valid_m <- which(!sapply(monthly_maps[[primary_model]], is.null))
  for (m in valid_m) {
    r_m <- monthly_maps[[primary_model]][[m]]
    if (is.null(r_m)) next
    tryCatch({
      r_m_al  <- tryCatch(terra::resample(r_m, rd_log_norm, method="bilinear"),
                          error=function(e) r_m)
      rm_max  <- max(terra::values(r_m_al, mat=FALSE), na.rm=TRUE)
      rm_norm <- if (rm_max>0) r_m_al/rm_max else r_m_al
      lapi_m  <- rm_norm * rd_log_norm
      names(lapi_m) <- sprintf("LAPI_%s", month.abb[m])
      lapi_monthly_list[[m]] <- lapi_m
      terra::writeRaster(
        lapi_m,
        file.path(livestock_dir_out, sprintf("LAPI_%02d_%s.tif",m,month.abb[m])),
        overwrite=TRUE)
    }, error=function(e)
      cat(sprintf("  LAPI %s failed: %s\n", month.name[m], e$message)))
  }
}
cat(sprintf("  LAPI monthly rasters: %d/12\n\n",
            sum(!sapply(lapi_monthly_list,is.null))))

# ══════════════════════════════════════════════════════════════════════════════
# 2.13.6  LAPI MONTHLY MAPS
# ══════════════════════════════════════════════════════════════════════════════
cat("── 2.13.6  LAPI monthly maps ─────────────────────────────\n")
n_lapi_mm <- 0L
for (m in seq_len(12L)) {
  lapi_m <- lapi_monthly_list[[m]]
  if (is.null(lapi_m)) next
  tryCatch({
    .render_risk_panel(
      lapi_m, risk_pal, "LAPI",
      sprintf("LAPI — %s", month.name[m]),
      file.path(livestock_dir_out, sprintf("LAPI_map_%02d_%s.png",m,month.abb[m])))
    n_lapi_mm <- n_lapi_mm + 1L
  }, error=function(e) {
    if (dev.cur()>1L) dev.off()
    cat(sprintf("  LAPI map %s failed: %s\n",month.name[m],e$message))
  })
}
cat(sprintf("  LAPI monthly maps: %d/12\n\n", n_lapi_mm))

# ══════════════════════════════════════════════════════════════════════════════
# 2.13.7  LAPI DISTRICT MONTHLY HEATMAPS
# ══════════════════════════════════════════════════════════════════════════════
if (has_dist_vect && has_ug_districts &&
    sum(!sapply(lapi_monthly_list,is.null))>0L) {
  cat("── 2.13.7  LAPI district monthly heatmaps ────────────────\n")
  lapi_recs <- list()
  for (m in which(!sapply(lapi_monthly_list,is.null))) {
    lapi_m <- lapi_monthly_list[[m]]
    tryCatch({
      if (!terra::same.crs(lapi_m,dist_vect))
        lapi_m <- terra::project(lapi_m, terra::crs(dist_vect))
      zs_lm <- terra::zonal(lapi_m, dist_vect, fun="mean", na.rm=TRUE)
      lapi_recs[[length(lapi_recs)+1L]] <- data.frame(
        district  = uganda_districts$district_clean,
        subregion = uganda_districts$subregion,
        region    = uganda_districts$region,
        month_num = m, month_name = month.name[m],
        mean_lapi = round(zs_lm[[ncol(zs_lm)]],4),
        stringsAsFactors=FALSE)
    }, error=function(e)
      cat(sprintf("  zonal %s failed: %s\n",month.name[m],e$message)))
  }
  if (length(lapi_recs)>0L) {
    dist_lapi_monthly <- do.call(rbind, lapi_recs)
    rownames(dist_lapi_monthly) <- NULL
    write.csv(dist_lapi_monthly,
              file.path(dir_tables,"LAPI_district_monthly.csv"), row.names=FALSE)
    assign("dist_lapi_monthly",dist_lapi_monthly,envir=.GlobalEnv)
    
    dist_lapi_annual <- aggregate(
      mean_lapi~district+subregion+region,
      data=dist_lapi_monthly, FUN=mean, na.rm=TRUE)
    dist_lapi_annual <- dist_lapi_annual[order(-dist_lapi_annual$mean_lapi),]
    dist_lapi_annual$rank <- seq_len(nrow(dist_lapi_annual))
    q_brk <- quantile(dist_lapi_annual$mean_lapi, c(0,.2,.4,.6,.8,1), na.rm=TRUE)
    if (length(unique(q_brk))<6L)
      q_brk <- seq(min(dist_lapi_annual$mean_lapi,na.rm=TRUE),
                   max(dist_lapi_annual$mean_lapi,na.rm=TRUE),length.out=6L)
    dist_lapi_annual$lapi_category <- cut(
      dist_lapi_annual$mean_lapi, breaks=q_brk,
      labels=c("Very Low","Low","Moderate","High","Very High"),
      include.lowest=TRUE)
    write.csv(dist_lapi_annual,
              file.path(dir_tables,"LAPI_district_annual.csv"), row.names=FALSE)
    cat("Top 10 LAPI districts:\n")
    print(head(dist_lapi_annual[,c("rank","district","mean_lapi",
                                   "lapi_category")],10))
    cat("\n")
    
    n_lapi_hm <- 0L
    for (sub in sort(unique(dist_lapi_monthly$subregion))) {
      sub_d  <- dist_lapi_monthly[dist_lapi_monthly$subregion==sub,]
      vd     <- sub_d[!is.na(sub_d$mean_lapi),]
      dists  <- sort(unique(sub_d$district))
      tryCatch({
        hm <- matrix(NA_real_, nrow=length(dists), ncol=12L,
                     dimnames=list(dists,month.abb))
        for (i in seq_len(nrow(vd))) {
          d<-vd$district[i]; mi<-vd$month_num[i]; v<-vd$mean_lapi[i]
          if (!is.na(d)&&!is.na(mi)&&!is.na(v)&&mi>=1L&&mi<=12L&&d%in%dists)
            hm[d,month.abb[mi]] <- v
        }
        if (sum(!is.na(hm))==0L) next
        fig_h <- max(4, length(dists)*0.45)
        png(file.path(vuln_hm_dir, sprintf("LAPI_heatmap_%s.png",gsub(" ","_",sub))),
            width=14, height=fig_h, units="in", res=300)
        par(mar=c(5,12,4,2))
        fields::image.plot(
          x=1:12, y=seq_along(dists), z=t(hm),
          col=heat_pal, zlim=c(0,1), xlab="Month", ylab="",
          main=sprintf("%s — Monthly LAPI",sub),
          axes=FALSE, legend.lab="LAPI",
          legend.cex=0.85, legend.width=1.2, axis.args=list(cex.axis=0.8))
        axis(1,at=1:12,labels=month.abb,cex.axis=0.9)
        axis(2,at=seq_along(dists),labels=dists,las=2,cex.axis=0.85)
        box(); dev.off()
        n_lapi_hm <- n_lapi_hm+1L
      }, error=function(e){
        if (dev.cur()>1L) dev.off()
        cat(sprintf("  heatmap %s failed: %s\n",sub,e$message))})
    }
    cat(sprintf("  LAPI heatmaps: %d\n\n", n_lapi_hm))
  }
}

# ══════════════════════════════════════════════════════════════════════════════
# 2.13.8  LAPI TOP-10 HOTSPOT TABLE
# ══════════════════════════════════════════════════════════════════════════════
if (has_dist_vect && has_ug_districts) {
  cat("── 2.13.8  LAPI hotspot table ────────────────────────────\n")
  tryCatch({
    zs_s  <- terra::zonal(annual_mean,dist_vect,fun="mean",na.rm=TRUE)
    zs_rd <- terra::zonal(rd_aligned, dist_vect,fun="mean",na.rm=TRUE)
    zs_lr <- terra::zonal(lapi_annual,dist_vect,fun="mean",na.rm=TRUE)
    hs    <- data.frame(
      district         = uganda_districts$district_clean,
      subregion        = uganda_districts$subregion,
      mean_suitability = round(zs_s[[ncol(zs_s)]],  4),
      mean_livestock   = round(zs_rd[[ncol(zs_rd)]], 2),
      mean_lapi        = round(zs_lr[[ncol(zs_lr)]], 4),
      stringsAsFactors=FALSE)
    hs <- hs[order(-hs$mean_lapi,na.last=TRUE),]
    hs$rank <- seq_len(nrow(hs))
    write.csv(hs,file.path(dir_tables,"LAPI_district_hotspot.csv"),
              row.names=FALSE)
    print(head(hs[,c("rank","district","subregion",
                     "mean_suitability","mean_livestock","mean_lapi")],10))
    cat("\n")
  }, error=function(e) cat(sprintf("  LAPI hotspot failed: %s\n",e$message)))
}

# ══════════════════════════════════════════════════════════════════════════════
# Initialise Stage 2 objects
# ══════════════════════════════════════════════════════════════════════════════
HEPI_monthly_list <- vector("list",12L)
n_HEPI_hm         <- 0L
dist_HEPI_monthly <- NULL

if (p_contact_ok) {
  
  # ════════════════════════════════════════════════════════════════════════════
  # STAGE 2 — HUMAN EXPOSURE POTENTIAL INDEX (HEPI)
  #   HEPIᵢ = LAPIᵢ × log(Pop_ruralᵢ + 1)_norm
  # ════════════════════════════════════════════════════════════════════════════
  cat("══════════════════════════════════════════════════════════\n")
  cat("STAGE 2 — HUMAN EXPOSURE POTENTIAL INDEX (HEPI)\n")
  cat("   HEPIᵢ = LAPIᵢ × log(Pop_ruralᵢ + 1)_norm\n")
  cat("══════════════════════════════════════════════════════════\n\n")
  
  p_log_norm_aligned <- tryCatch(
    terra::resample(p_log_norm, lapi_annual, method="bilinear"),
    error=function(e) p_log_norm)
  
  HEPI_annual        <- lapi_annual * p_log_norm_aligned
  names(HEPI_annual) <- "human_exposure_potential_index"
  
  HEPI_v <- terra::values(HEPI_annual, mat=FALSE)
  HEPI_v <- HEPI_v[!is.na(HEPI_v) & is.finite(HEPI_v)]
  cat(sprintf("  HEPI valid pixels : %d\n",  length(HEPI_v)))
  cat(sprintf("  HEPI raw range    : %.6f – %.6f\n", min(HEPI_v), max(HEPI_v)))
  cat(sprintf("  HEPI 50pct        : %.6f\n", quantile(HEPI_v,0.50)))
  cat(sprintf("  HEPI 90pct        : %.6f\n", quantile(HEPI_v,0.90)))
  if (max(HEPI_v)==0) cat("  WARNING: HEPI all zero — check p_log_norm.\n")
  
  HEPI_max  <- max(HEPI_v)
  HEPI_norm <- if (HEPI_max>0) HEPI_annual/HEPI_max else HEPI_annual
  names(HEPI_norm) <- "HEPI_norm"
  hn_v <- terra::values(HEPI_norm, mat=FALSE)
  cat(sprintf("  HEPI norm 50pct   : %.5f\n", quantile(hn_v,0.50,na.rm=TRUE)))
  cat(sprintf("  HEPI norm 98pct   : %.5f\n\n", quantile(hn_v,0.98,na.rm=TRUE)))
  
  terra::writeRaster(HEPI_annual,
                     file.path(human_dir_out,"HEPI_annual.tif"), overwrite=TRUE)
  terra::writeRaster(HEPI_norm,
                     file.path(human_dir_out,"HEPI_annual_norm.tif"), overwrite=TRUE)
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.9  HEPI ANNUAL MAP
  # ════════════════════════════════════════════════════════════════════════════
  cat("── 2.13.9  HEPI annual map ──────────────────────────────\n")
  HEPI_map_path <- file.path(human_dir_out, "HEPI_annual_map.png")
  tryCatch(
    .render_risk_panel(HEPI_norm, risk_pal, "HEPI", " ", HEPI_map_path),
    error=function(e) {
      if (dev.cur()>1L) dev.off()
      cat(sprintf("  HEPI map failed: %s\n", e$message))
    })
  cat("  HEPI annual map saved.\n")
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.10  SIDE-BY-SIDE COMPARISON MAP
  # ════════════════════════════════════════════════════════════════════════════
  cat("── 2.13.10 LAPI vs HEPI comparison map ──────────────────\n")
  tryCatch({
    tmp_lapi <- file.path(dir_maps, "tmp_lapi_panel.png")
    tmp_hepi <- file.path(dir_maps, "tmp_hepi_panel.png")
    
    .render_risk_panel(lapi_annual, risk_pal, "LAPI",
                       "Stage 1: Livestock Amplification Potential Index",
                       tmp_lapi, width_in=11, height_in=9)
    .render_risk_panel(HEPI_norm, risk_pal, "HEPI",
                       "Stage 2: Human Exposure Potential Index",
                       tmp_hepi, width_in=11, height_in=9)
    
    comp_path <- file.path(dir_figures, "LAPI_vs_HEPI_comparison.png")
    .stitch_panels(tmp_lapi, tmp_hepi, comp_path)
    
    if (file.exists(tmp_lapi)) unlink(tmp_lapi)
    if (file.exists(tmp_hepi)) unlink(tmp_hepi)
    cat(sprintf("  Comparison map saved: %s\n", comp_path))
  }, error=function(e) {
    if (dev.cur()>1L) dev.off()
    cat(sprintf("  Comparison map failed: %s\n", e$message))
  })
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.11  HEPI HIGH-CONFIDENCE ZONES (80th percentile)
  # ════════════════════════════════════════════════════════════════════════════
  cat("── 2.13.11 HEPI high-confidence zones ───────────────────\n")
  high_hepi   <- NULL
  lapi_p80_hs <- NA_real_
  pc_p80_hs   <- NA_real_
  n_high_h    <- 0L
  
  tryCatch({
    lapi_v2 <- terra::values(lapi_annual,        mat=FALSE)
    pc_v2   <- terra::values(p_log_norm_aligned, mat=FALSE)
    lapi_p80 <- quantile(lapi_v2, 0.80, na.rm=TRUE)
    pc_p80   <- quantile(pc_v2,   0.80, na.rm=TRUE)
    
    high_hepi <- terra::ifel(
      lapi_annual>=lapi_p80 & p_log_norm_aligned>=pc_p80, 1L, 0L)
    names(high_hepi) <- "high_exposure_zone"
    n_high_h <- sum(terra::values(high_hepi,mat=FALSE)==1L, na.rm=TRUE)
    n_tot_h  <- sum(!is.na(terra::values(HEPI_norm,mat=FALSE)))
    cat(sprintf("  High-exposure: %d (%.1f%%)\n\n", n_high_h, n_high_h/n_tot_h*100))
    
    terra::writeRaster(high_hepi,
                       file.path(human_dir_out,"HEPI_high_exposure_zones.tif"),
                       overwrite=TRUE)
    
    hs_plot <- if (!is.null(nat_boundary))
      tryCatch(terra::mask(high_hepi,nat_boundary),
               error=function(e) high_hepi) else high_hepi
    
    png(file.path(human_dir_out,"HEPI_high_exposure_zones.png"),
        width=11, height=9, units="in", res=300)
    par(mar=c(3.5,3.5,3,1), bg="white")
    terra::plot(hs_plot, col=c("grey85","#08519C"),
                main="", legend=FALSE, axes=FALSE, box=FALSE)
    if (has_dist_vect) {
      terra::plot(dist_vect,   border="grey65",lwd=0.35,col=NA,add=TRUE)
      if (!is.null(nat_boundary))
        terra::plot(nat_boundary,border="black", lwd=1.0, col=NA,add=TRUE)
    }
    graphics::title(
      main=sprintf("High Human Exposure Zones\nLAPI≥%.2f & P_contact≥%.2f",
                   lapi_p80, pc_p80),
      col.main="black", cex.main=1.0, font.main=2)
    graphics::legend("bottomright",
                     legend=c("Below threshold","High-exposure"),
                     fill=c("grey85","#08519C"),
                     bty="n", cex=0.85, text.col="black")
    dev.off()
    lapi_p80_hs <- lapi_p80; pc_p80_hs <- pc_p80
    assign("high_hepi",   high_hepi,   envir=.GlobalEnv)
    assign("lapi_p80_hs", lapi_p80_hs, envir=.GlobalEnv)
    assign("pc_p80_hs",   pc_p80_hs,   envir=.GlobalEnv)
    cat("  HEPI zones map saved.\n")
  }, error=function(e){
    if (dev.cur()>1L) dev.off()
    cat(sprintf("  HEPI zones failed: %s\n", e$message))})
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.12  HEPI SPATIAL CORRELATION
  # ════════════════════════════════════════════════════════════════════════════
  cat("── 2.13.12 HEPI spatial correlation ────────────────────\n")
  tryCatch({
    lapi_v3 <- terra::values(lapi_annual,        mat=FALSE)
    pc_v3   <- terra::values(p_log_norm_aligned, mat=FALSE)
    ok_hs   <- !is.na(lapi_v3) & !is.na(pc_v3)
    cp2 <- cor(lapi_v3[ok_hs], pc_v3[ok_hs], method="pearson")
    cs2 <- cor(lapi_v3[ok_hs], pc_v3[ok_hs], method="spearman")
    cat(sprintf("  Pearson r = %.4f | Spearman ρ = %.4f\n\n", cp2, cs2))
    write.csv(data.frame(
      metric=c("Pearson_r","Spearman_rho"),
      value =round(c(cp2,cs2),4), n_pixels=sum(ok_hs)),
      file.path(dir_tables,"HEPI_LAPI_Pcontact_correlation.csv"),
      row.names=FALSE)
  }, error=function(e) cat(sprintf("  HEPI corr failed: %s\n",e$message)))
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.13  HEPI DISTRICT PRIORITY PLOT  (UNIFORM with 2.13.4)
  #   District index = product of district means:
  #     LAPI_d = mean(suit_norm)_d × mean(rd_log_norm)_d
  #     HEPI_d = LAPI_d × mean(p_log_norm)_d
  #   Priority set = top 20% of districts (>= 80th-percentile iso-index contour)
  #   Axes: x = district LAPI (product of means), y = mean rural contact population
  # ════════════════════════════════════════════════════════════════════════════
  if (has_dist_vect && has_ug_districts) {
    cat("── 2.13.13 HEPI district priority (80th-pctl iso-index) ─\n")
    tryCatch({
      zs_suit_h <- .zonal_mw(suit_norm,          dist_vect, fun="mean",na.rm=TRUE)
      zs_rd_h   <- .zonal_mw(rd_log_norm,        dist_vect, fun="mean",na.rm=TRUE)
      zs_pc_q   <- .zonal_mw(p_log_norm_aligned, dist_vect, fun="mean",na.rm=TRUE)
      
      quad_hepi <- data.frame(
        district       = uganda_districts$district_clean,
        subregion      = uganda_districts$subregion,
        mean_suit      = round(zs_suit_h[[ncol(zs_suit_h)]], 4),
        mean_ls        = round(zs_rd_h[[ncol(zs_rd_h)]],     4),
        mean_p_contact = round(zs_pc_q[[ncol(zs_pc_q)]],     4),
        stringsAsFactors=FALSE)
      
      # District LAPI (product of means), then district HEPI (× contact-pop mean)
      quad_hepi$mean_lapi <- round(quad_hepi$mean_suit * quad_hepi$mean_ls, 4)
      quad_hepi$mean_hepi <- round(quad_hepi$mean_lapi * quad_hepi$mean_p_contact, 4)
      
      quad_hepi_plot <- quad_hepi[
        !grepl("kampala", tolower(quad_hepi$district), fixed=TRUE) &
          !is.na(quad_hepi$mean_hepi), ]
      cat(sprintf("  Districts after Kampala / all-water removal : %d\n",
                  nrow(quad_hepi_plot)))
      
      # 80th-percentile iso-index level (top 20%)
      k_hepi <- as.numeric(quantile(quad_hepi_plot$mean_hepi,
                                    PRIORITY_PCTL, na.rm=TRUE))
      cat(sprintf("  Iso-index contour level k (80th pctl) : %.6f\n", k_hepi))
      
      quad_hepi_plot$priority <- quad_hepi_plot$mean_hepi >= k_hepi
      quad_hepi$priority <- NA
      quad_hepi$priority[
        !grepl("kampala", tolower(quad_hepi$district), fixed=TRUE) &
          !is.na(quad_hepi$mean_hepi)] <- quad_hepi_plot$priority
      
      n_pri_h <- sum(quad_hepi_plot$priority, na.rm=TRUE)
      cat(sprintf("  Priority districts (top 20%%) : %d / %d\n\n",
                  n_pri_h, nrow(quad_hepi_plot)))
      
      label_hepi       <- quad_hepi_plot[quad_hepi_plot$priority %in% TRUE, ]
      label_hepi$lbl_x <- label_hepi$mean_lapi
      label_hepi$lbl_y <- label_hepi$mean_p_contact
      
      x_max2 <- max(quad_hepi_plot$mean_lapi,      na.rm=TRUE) * 1.12
      y_max2 <- max(quad_hepi_plot$mean_p_contact, na.rm=TRUE) * 1.04
      
      iso_line2   <- .iso_line_df(k_hepi,   x_max2, y_max2)
      iso_ribbon2 <- .iso_ribbon_df(k_hepi, x_max2, y_max2)
      
      p_quad_hepi <- ggplot2::ggplot(
        quad_hepi_plot,
        ggplot2::aes(x = mean_lapi, y = mean_p_contact)) +
        ggplot2::geom_ribbon(
          data = iso_ribbon2, inherit.aes = FALSE,
          ggplot2::aes(x = x, ymin = ymin, ymax = ymax),
          fill = PRIORITY_FILL, alpha = 0.08) +
        ggplot2::geom_line(
          data = iso_line2, inherit.aes = FALSE,
          ggplot2::aes(x = x, y = y),
          colour = CONTOUR_COL, linewidth = 0.8) +
        ggplot2::geom_point(
          ggplot2::aes(fill = mean_hepi),
          shape = 21, size = PT_SIZE, stroke = 0.5,
          colour = "black", alpha = 0.95) +
        ggplot2::scale_fill_gradientn(
          colours = index_pal, name = "District\nHEPI") +
        ggplot2::expand_limits(x = x_max2, y = y_max2) +
        ggplot2::coord_cartesian(clip = "off") +
        ggplot2::labs(
          title = " ",
          subtitle = sprintf(
            "Priority districts: top 20%% by district HEPI (iso-index contour, HEPI \u2265 %.4f)",
            k_hepi),
          x = "District LAPI  [mean S_norm × mean log(R+1)_norm]",
          y = "Mean rural contact population  [mean log(Pop+1)_norm, 95pct]",
          caption = " ") +
        ggplot2::theme_minimal(base_size = AXIS_TEXT_SZ) +
        ggplot2::theme(
          legend.position   = "right",
          legend.key.height = ggplot2::unit(1.4, "cm"),
          legend.text       = ggplot2::element_text(size = LEG_TEXT_SZ),
          legend.title      = ggplot2::element_text(size = LEG_TITLE_SZ, face="bold"),
          plot.title        = ggplot2::element_text(face="bold", size=AXIS_TITLE_SZ),
          plot.subtitle     = ggplot2::element_text(size = SUBTITLE_SZ + 4,
                                                    colour = "#7A0177", face = "bold"),
          axis.title        = ggplot2::element_text(size = AXIS_TITLE_SZ),
          axis.text         = ggplot2::element_text(size = AXIS_TEXT_SZ),
          panel.grid.minor  = ggplot2::element_blank(),
          plot.caption      = ggplot2::element_text(size = CAPTION_SZ, colour="grey50"),
          plot.margin       = ggplot2::margin(15, 25, 15, 15))
      
      if (nrow(label_hepi)>0L) {
        if (has_ggrepel) {
          repel_args_hs <- list(
            data          = label_hepi,
            mapping       = ggplot2::aes(x=lbl_x, y=lbl_y, label=district),
            inherit.aes   = FALSE, size = LBL_DISTRICT, colour = "grey10",
            max.overlaps  = Inf, box.padding = REPEL_BOX_PAD,
            point.padding = REPEL_PT_PAD, segment.size = 0.3,
            segment.color = "grey50", min.segment.length = 0.15,
            force = REPEL_FORCE, force_pull = REPEL_FORCE_PULL,
            direction = "both", seed = 42L)
          if (ggrepel_halos) { repel_args_hs$bg.colour <- "white"; repel_args_hs$bg.r <- 0.15 }
          p_quad_hepi <- p_quad_hepi + do.call(ggrepel::geom_text_repel, repel_args_hs)
        } else {
          p_quad_hepi <- p_quad_hepi +
            ggplot2::geom_text(
              data = label_hepi,
              mapping = ggplot2::aes(x=lbl_x, y=lbl_y, label=district),
              inherit.aes=FALSE, size=LBL_DISTRICT, colour="grey10", hjust=-0.08)
        }
      }
      
      ggplot2::ggsave(
        file.path(dir_figures,"HEPI_district_quadrant.png"),
        p_quad_hepi, width=20, height=16, dpi=300, bg="white")
      write.csv(quad_hepi,
                file.path(dir_tables,"HEPI_district_quadrant.csv"), row.names=FALSE)
      assign("quad_hepi", quad_hepi, envir=.GlobalEnv)
      assign("k_hepi",    k_hepi,    envir=.GlobalEnv)
      cat(sprintf("  HEPI priority plot saved — %d districts labelled.\n\n",
                  nrow(label_hepi)))
    }, error=function(e)
      cat(sprintf("  HEPI priority plot failed: %s\n", e$message)))
  }
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.14  HEPI MONTHLY RASTERS
  # ════════════════════════════════════════════════════════════════════════════
  cat("── 2.13.14 HEPI monthly rasters ────────────────────────\n")
  HEPI_monthly_list <- vector("list",12L)
  if (!is.null(primary_model)) {
    valid_hs <- which(!sapply(monthly_maps[[primary_model]],is.null))
    for (m in valid_hs) {
      r_m <- monthly_maps[[primary_model]][[m]]
      if (is.null(r_m)) next
      tryCatch({
        r_m_al  <- tryCatch(terra::resample(r_m, annual_mean, method="bilinear"),
                            error=function(e) r_m)
        rm_max  <- max(terra::values(r_m_al,mat=FALSE),na.rm=TRUE)
        rm_norm <- if (rm_max>0) r_m_al/rm_max else r_m_al
        lapi_m  <- rm_norm * rd_log_norm
        pc_m    <- tryCatch(terra::resample(p_log_norm, lapi_m, method="bilinear"),
                            error=function(e) p_log_norm)
        hepi_raw  <- lapi_m * pc_m
        hepi_mmax <- max(terra::values(hepi_raw,mat=FALSE),na.rm=TRUE)
        hepi_m    <- if (hepi_mmax>0) hepi_raw/hepi_mmax else hepi_raw
        names(hepi_m) <- sprintf("HEPI_%s",month.abb[m])
        HEPI_monthly_list[[m]] <- hepi_m
        terra::writeRaster(
          hepi_m,
          file.path(human_dir_out, sprintf("HEPI_%02d_%s.tif",m,month.abb[m])),
          overwrite=TRUE)
      }, error=function(e)
        cat(sprintf("  HEPI %s failed: %s\n",month.name[m],e$message)))
    }
  }
  cat(sprintf("  HEPI monthly rasters: %d/12\n\n",
              sum(!sapply(HEPI_monthly_list,is.null))))
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.15  HEPI MONTHLY MAPS
  # ════════════════════════════════════════════════════════════════════════════
  cat("── 2.13.15 HEPI monthly maps ───────────────────────────\n")
  n_HEPI_mm <- 0L
  for (m in seq_len(12L)) {
    hepi_m <- HEPI_monthly_list[[m]]
    if (is.null(hepi_m)) next
    tryCatch({
      .render_risk_panel(
        hepi_m, risk_pal, "HEPI",
        sprintf("HEPI — %s", month.name[m]),
        file.path(human_dir_out, sprintf("HEPI_map_%02d_%s.png",m,month.abb[m])))
      n_HEPI_mm <- n_HEPI_mm+1L
    }, error=function(e){
      if (dev.cur()>1L) dev.off()
      cat(sprintf("  HEPI map %s failed: %s\n",month.name[m],e$message))
    })
  }
  cat(sprintf("  HEPI monthly maps: %d/12\n\n", n_HEPI_mm))
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.16  HEPI DISTRICT MONTHLY HEATMAPS
  # ════════════════════════════════════════════════════════════════════════════
  if (has_dist_vect && has_ug_districts &&
      sum(!sapply(HEPI_monthly_list,is.null))>0L) {
    cat("── 2.13.16 HEPI district monthly heatmaps ───────────────\n")
    HEPI_recs <- list()
    for (m in which(!sapply(HEPI_monthly_list,is.null))) {
      hepi_m <- HEPI_monthly_list[[m]]
      tryCatch({
        if (!terra::same.crs(hepi_m,dist_vect))
          hepi_m <- terra::project(hepi_m,terra::crs(dist_vect))
        zs_hm <- terra::zonal(hepi_m,dist_vect,fun="mean",na.rm=TRUE)
        HEPI_recs[[length(HEPI_recs)+1L]] <- data.frame(
          district  = uganda_districts$district_clean,
          subregion = uganda_districts$subregion,
          region    = uganda_districts$region,
          month_num = m, month_name = month.name[m],
          mean_HEPI = round(zs_hm[[ncol(zs_hm)]],4),
          stringsAsFactors=FALSE)
      }, error=function(e)
        cat(sprintf("  HEPI zonal %s failed: %s\n", month.name[m],e$message)))
    }
    if (length(HEPI_recs)>0L) {
      dist_HEPI_monthly <- do.call(rbind, HEPI_recs)
      rownames(dist_HEPI_monthly) <- NULL
      write.csv(dist_HEPI_monthly,
                file.path(dir_tables,"HEPI_district_monthly.csv"), row.names=FALSE)
      assign("dist_HEPI_monthly",dist_HEPI_monthly,envir=.GlobalEnv)
      
      dist_HEPI_annual <- aggregate(
        mean_HEPI~district+subregion+region,
        data=dist_HEPI_monthly, FUN=mean, na.rm=TRUE)
      dist_HEPI_annual <- dist_HEPI_annual[order(-dist_HEPI_annual$mean_HEPI),]
      dist_HEPI_annual$rank <- seq_len(nrow(dist_HEPI_annual))
      q_brk2 <- quantile(dist_HEPI_annual$mean_HEPI, c(0,.2,.4,.6,.8,1),na.rm=TRUE)
      if (length(unique(q_brk2))<6L)
        q_brk2 <- seq(min(dist_HEPI_annual$mean_HEPI,na.rm=TRUE),
                      max(dist_HEPI_annual$mean_HEPI,na.rm=TRUE),length.out=6L)
      dist_HEPI_annual$HEPI_category <- cut(
        dist_HEPI_annual$mean_HEPI, breaks=q_brk2,
        labels=c("Very Low","Low","Moderate","High","Very High"),
        include.lowest=TRUE)
      write.csv(dist_HEPI_annual,
                file.path(dir_tables,"HEPI_district_annual.csv"), row.names=FALSE)
      cat("Top 10 HEPI districts:\n")
      print(head(dist_HEPI_annual[,c("rank","district",
                                     "mean_HEPI","HEPI_category")],10))
      cat("\n")
      
      n_HEPI_hm <- 0L
      for (sub in sort(unique(dist_HEPI_monthly$subregion))) {
        sub_h   <- dist_HEPI_monthly[dist_HEPI_monthly$subregion==sub,]
        vh      <- sub_h[!is.na(sub_h$mean_HEPI),]
        dists_h <- sort(unique(sub_h$district))
        tryCatch({
          hm_h <- matrix(NA_real_,nrow=length(dists_h),ncol=12L,
                         dimnames=list(dists_h,month.abb))
          for (i in seq_len(nrow(vh))) {
            d<-vh$district[i]; mi<-vh$month_num[i]; v<-vh$mean_HEPI[i]
            if (!is.na(d)&&!is.na(mi)&&!is.na(v)&&mi>=1L&&mi<=12L&&d%in%dists_h)
              hm_h[d,month.abb[mi]] <- v
          }
          if (sum(!is.na(hm_h))==0L) next
          fig_h2 <- max(4,length(dists_h)*0.45)
          png(file.path(spillover_hm_dir, sprintf("HEPI_heatmap_%s.png",gsub(" ","_",sub))),
              width=14, height=fig_h2, units="in", res=300)
          par(mar=c(5,12,4,2))
          fields::image.plot(
            x=1:12, y=seq_along(dists_h), z=t(hm_h),
            col=heat_pal, zlim=c(0,1), xlab="Month", ylab="",
            main=sprintf("%s — Monthly HEPI",sub),
            axes=FALSE, legend.lab="HEPI",
            legend.cex=0.85, legend.width=1.2, axis.args=list(cex.axis=0.8))
          axis(1,at=1:12,labels=month.abb,cex.axis=0.9)
          axis(2,at=seq_along(dists_h),labels=dists_h,las=2,cex.axis=0.85)
          box(); dev.off()
          n_HEPI_hm <- n_HEPI_hm+1L
        }, error=function(e){
          if (dev.cur()>1L) dev.off()
          cat(sprintf("  HEPI heatmap %s failed: %s\n",sub,e$message))})
      }
      cat(sprintf("  HEPI heatmaps: %d subregions\n\n", n_HEPI_hm))
    }
  }
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.17  HEPI TOP-10 HOTSPOT TABLE
  # ════════════════════════════════════════════════════════════════════════════
  if (has_dist_vect && has_ug_districts) {
    cat("── 2.13.17 HEPI hotspot table ───────────────────────────\n")
    tryCatch({
      zs_l3  <- terra::zonal(lapi_annual,        dist_vect, fun="mean",na.rm=TRUE)
      zs_pc3 <- terra::zonal(p_log_norm_aligned, dist_vect, fun="mean",na.rm=TRUE)
      zs_h3  <- terra::zonal(HEPI_norm,          dist_vect, fun="mean",na.rm=TRUE)
      fc_col <- if (nlc_ok && !is.null(f_contact_rast)) {
        zs_fc <- terra::zonal(f_contact_rast,dist_vect, fun="mean",na.rm=TRUE)
        round(zs_fc[[ncol(zs_fc)]],4)
      } else NA_real_
      
      hs_tbl <- data.frame(
        district       = uganda_districts$district_clean,
        subregion      = uganda_districts$subregion,
        mean_lapi      = round(zs_l3[[ncol(zs_l3)]],  4),
        mean_p_contact = round(zs_pc3[[ncol(zs_pc3)]],4),
        mean_f_contact = fc_col,
        mean_HEPI      = round(zs_h3[[ncol(zs_h3)]],  4),
        stringsAsFactors=FALSE)
      hs_tbl <- hs_tbl[order(-hs_tbl$mean_HEPI,na.last=TRUE),]
      hs_tbl$rank <- seq_len(nrow(hs_tbl))
      write.csv(hs_tbl,
                file.path(dir_tables,"HEPI_district_hotspot.csv"), row.names=FALSE)
      cat("Top 10 HEPI districts:\n")
      print(head(hs_tbl[,c("rank","district","subregion",
                           "mean_lapi","mean_p_contact",
                           "mean_f_contact","mean_HEPI")],10))
      cat("\n")
    }, error=function(e)
      cat(sprintf("  HEPI hotspot failed: %s\n",e$message)))
  }
  
  # ════════════════════════════════════════════════════════════════════════════
  # 2.13.18  SAVE KEY OBJECTS
  # ════════════════════════════════════════════════════════════════════════════
  assign("lapi_annual",        lapi_annual,        envir=.GlobalEnv)
  assign("lapi_raw",           lapi_raw,           envir=.GlobalEnv)
  assign("HEPI_annual",        HEPI_annual,        envir=.GlobalEnv)
  assign("HEPI_norm",          HEPI_norm,          envir=.GlobalEnv)
  assign("lapi_monthly_list",  lapi_monthly_list,  envir=.GlobalEnv)
  assign("HEPI_monthly_list",  HEPI_monthly_list,  envir=.GlobalEnv)
  assign("p_contact",          p_contact,          envir=.GlobalEnv)
  assign("p_log_norm",         p_log_norm,         envir=.GlobalEnv)
  assign("p_log_norm_aligned", p_log_norm_aligned, envir=.GlobalEnv)
  assign("f_contact_rast",     f_contact_rast,     envir=.GlobalEnv)
  assign("rd_log_norm",        rd_log_norm,        envir=.GlobalEnv)
  assign("urban30_mask",       urban30_mask,       envir=.GlobalEnv)
  
} # end if (p_contact_ok)

# ══════════════════════════════════════════════════════════════════════════════
# RUNTIME SUMMARY
# ══════════════════════════════════════════════════════════════════════════════
cat("\n── Section 2.13 output summary ─────────────────────────\n")
.chk <- function(p) if (file.exists(p)) "saved" else "MISSING"

cat("\n  STAGE 1 — LAPI\n")
cat(sprintf("  %-50s %s\n","LAPI_annual.tif",
            .chk(file.path(livestock_dir_out,"LAPI_annual.tif"))))
cat(sprintf("  %-50s %s\n","LAPI_annual_map.png",
            .chk(file.path(livestock_dir_out,"LAPI_annual_map.png"))))
cat(sprintf("  %-50s %d/12\n","LAPI monthly rasters",
            sum(sapply(seq_len(12),function(m)
              file.exists(file.path(livestock_dir_out,
                                    sprintf("LAPI_%02d_%s.tif",m,month.abb[m])))))))
cat(sprintf("  %-50s %s\n","LAPI_district_quadrant.png",
            .chk(file.path(dir_figures,"LAPI_district_quadrant.png"))))

cat("\n  STAGE 2 — HEPI\n")
if (!p_contact_ok) {
  cat("  SKIPPED — P_contact not built.\n")
} else {
  cat(sprintf("  %-50s %s\n","HEPI_annual_map.png",
              .chk(file.path(human_dir_out,"HEPI_annual_map.png"))))
  cat(sprintf("  %-50s %s\n","LAPI_vs_HEPI_comparison.png",
              .chk(file.path(dir_figures,"LAPI_vs_HEPI_comparison.png"))))
  cat(sprintf("  %-50s %d/12\n","HEPI monthly rasters",
              sum(sapply(seq_len(12),function(m)
                file.exists(file.path(human_dir_out,
                                      sprintf("HEPI_%02d_%s.tif",m,month.abb[m])))))))
  cat(sprintf("  %-50s %s\n","HEPI_district_quadrant.png",
              .chk(file.path(dir_figures,"HEPI_district_quadrant.png"))))
  cat(sprintf("  %-50s %s\n","HEPI_district_hotspot.csv",
              .chk(file.path(dir_tables,"HEPI_district_hotspot.csv"))))
}
cat("\n────────────────────────────────────────────────────────\n\n")
.log("Section 2.13 v12 complete (product-of-means index; 80th-pctl priority; green-red fill, outlined dots, subtitle note)")
cat("===================================================\n")
cat("SECTION 2.13 COMPLETE\n")
cat("Proceed to section_2_14_lc_attribution.R\n")
cat("===================================================\n\n")





############################################
# SECTION 2.14 — LAND COVER ATTRIBUTION
# REQUIRES: final_rf, final_xgb, final_brt,
#   softmax_w, predictor_cols, topography,
#   monthly_weather_cache, clim_means,
#   mean_lc_raster, annual_lc_cache,
#   ruminant_density, valid_months,
#   LC_ATTR_YEAR_A, LC_ATTR_YEAR_B,
#   feature_labels,
#   dir_maps, dir_figures, dir_tables, .log
#
# NOTE: Uses .build_lag_raster + .build_env_stack
#   (redefined below so 2.14 runs standalone).
#
# EDIT (DLNM retired → discrete staggered lags):
#   - dlnm_weights_list removed from requirements.
#   - .lwi_raw_var() / .build_lwi_raster() replaced
#     by .build_lag_raster(): the driver's climatology
#     for the lagged month ((m-1-k) mod 12)+1.
#     Predictors: precip_lag1, precip_lag2, ndvi_lag1,
#     mndwi_lag1, tmin_c_lag1.
#   - .build_env_stack() now adds the current-month
#     weather raster (lag-0 support) and builds discrete
#     lag layers instead of LWI layers.
#   - clim_means must hold precip_mm, NDVI, MNDWI
#     (ANOMALY_VARS) AND tmin_c (clim_means patch) to
#     build all lag layers — run that patch first.
############################################

cat("===================================================\n")
cat("SECTION 2.14 — LAND COVER ATTRIBUTION\n")
cat("===================================================\n\n")

# ── Required objects ──────────────────────────────────────────────────────────
required_objects <- c("predictor_cols","topography","monthly_weather_cache",
                      "clim_means","mean_lc_raster",
                      "annual_lc_cache","ruminant_density","softmax_w",
                      "valid_months","LC_ATTR_YEAR_A","LC_ATTR_YEAR_B",
                      "feature_labels","dir_maps","dir_figures",
                      "dir_tables",".log")
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Section 2.14 — missing:", paste(missing_obj, collapse=", ")))

# ── Shared water-body mask + uniform map fonts ────────────────────────────────
# Sets water-body pixels to NA so lakes are blanked on every map AND excluded
# from aggregation (full masking). Identical helper across 2.10, 2.13, 2.14, KDE.
WATER_SHP <- "C:/personal/personal/QGIS/shapefiles uganda waterbodies/Ug_Waterbodies/Ug_Waterbodies.shp"
if (!exists("water_vect") || is.null(water_vect)) {
  water_vect <- tryCatch(terra::vect(WATER_SHP), error = function(e) NULL)
  if (is.null(water_vect))
    cat("  [WARN] water shapefile not loaded — maps will NOT mask water\n")
  else
    cat(sprintf("  Water mask loaded: %d features\n", nrow(water_vect)))
}
.mask_water <- function(r) {
  if (is.null(r) || is.null(water_vect)) return(r)
  wv <- tryCatch(
    if (!terra::same.crs(water_vect, r))
      terra::project(water_vect, terra::crs(r)) else water_vect,
    error = function(e) NULL)
  if (is.null(wv)) return(r)
  tryCatch(terra::mask(r, wv, inverse = TRUE), error = function(e) r)
}

MAP_CEX_MAIN <- 1.3
MAP_LEG_CEX  <- 0.95
MAP_AXIS_CEX <- 0.9


# Verify attribution years
if (!LC_ATTR_YEAR_A %in% names(annual_lc_cache))
  stop(sprintf("LC_ATTR_YEAR_A '%s' not in annual_lc_cache", LC_ATTR_YEAR_A))
if (!LC_ATTR_YEAR_B %in% names(annual_lc_cache))
  stop(sprintf("LC_ATTR_YEAR_B '%s' not in annual_lc_cache", LC_ATTR_YEAR_B))

# LC variables actually in predictor_cols
lc_pred_vars <- predictor_cols[grepl("^lc_", predictor_cols)]
if (length(lc_pred_vars) == 0L)
  stop("No lc_ variables found in predictor_cols.")
cat(sprintf("LC predictor vars   : %s\n",
            paste(lc_pred_vars, collapse=", ")))
cat(sprintf("Attribution years   : %s → %s\n\n",
            LC_ATTR_YEAR_A, LC_ATTR_YEAR_B))

# ── Model availability ────────────────────────────────────────────────────────
models_available <- c(
  RF      = exists("final_rf")  && !is.null(final_rf),
  XGBoost = exists("final_xgb") && !is.null(final_xgb),
  BRT     = exists("final_brt") && !is.null(final_brt))
avail_model_names <- names(models_available)[models_available]
cat(sprintf("Models available    : %s\n", paste(avail_model_names, collapse=", ")))

softmax_w_aligned <- softmax_w[intersect(names(softmax_w), avail_model_names)]
if (length(softmax_w_aligned) == 0L) {
  softmax_w_aligned <- setNames(
    rep(1/length(avail_model_names), length(avail_model_names)),
    avail_model_names)
} else {
  softmax_w_aligned <- softmax_w_aligned / sum(softmax_w_aligned)
}

# ── Output directories ────────────────────────────────────────────────────────
attr_dir      <- file.path(dir_maps, "lc_attribution")
attr_maps_dir <- file.path(attr_dir, "lc_attribution_maps")
for (d in c(attr_dir, attr_maps_dir))
  if (!dir.exists(d)) dir.create(d, recursive = TRUE)

# ══════════════════════════════════════════════════════════════════════════════
# HELPERS — redefined here so 2.14 runs standalone
# ══════════════════════════════════════════════════════════════════════════════

.safe_resample <- function(r, label = "") {
  tryCatch({
    if (!terra::same.crs(r, topography))
      r <- terra::project(r, terra::crs(topography), method = "bilinear")
    terra::resample(r, topography, method = "bilinear")
  }, error = function(e) {
    cat(sprintf("  [WARN] resample failed (%s): %s\n", label, e$message))
    NULL
  })
}

# ── Map a lag predictor's base name to its clim_means key ────────────────────
.lag_clim_key <- function(base_var) {
  switch(base_var,
         "precip" = "precip_mm",
         "ndvi"   = "NDVI",
         "mndwi"  = "MNDWI",
         base_var)            # tmin_c → tmin_c
}

# ── Discrete lag raster builder ───────────────────────────────────────────────
# For a predictor like "precip_lag1" / "precip_lag2" and month m_num, return the
# driver's climatological raster for the lagged calendar month, resampled to the
# topography grid and named to match the predictor.
# OFFSET CONVENTION (matches training 1.5/1.7):
#   lag k -> month ((m_num - 1 - k) %% 12) + 1  (circular; lag1 = previous month)
# NULL if the required climatology layer is unavailable.
.build_lag_raster <- function(pred_name, m_num) {
  base_var <- sub("_lag[0-9]+$", "", pred_name)
  lag_k    <- suppressWarnings(
    as.integer(sub(".*_lag([0-9]+)$", "\\1", pred_name)))
  m_int    <- as.integer(m_num)
  
  if (is.na(lag_k)) {
    cat(sprintf("  [WARN] could not parse lag number from '%s'\n", pred_name))
    return(NULL)
  }
  
  clim_key <- .lag_clim_key(base_var)
  if (is.null(clim_means[[clim_key]])) {
    cat(sprintf("  [WARN] clim_means[[\"%s\"]] missing — cannot build %s\n",
                clim_key, pred_name))
    return(NULL)
  }
  
  lag_m <- ((m_int - 1L - lag_k) %% 12L) + 1L
  r_lag <- tryCatch(clim_means[[clim_key]][[lag_m]], error = function(e) NULL)
  if (is.null(r_lag)) {
    cat(sprintf("  [WARN] clim_means[[\"%s\"]][[%d]] missing (%s)\n",
                clim_key, lag_m, pred_name))
    return(NULL)
  }
  r_res <- .safe_resample(
    r_lag, sprintf("%s (lag%d -> m%02d)", pred_name, lag_k, lag_m))
  if (is.null(r_res)) return(NULL)
  names(r_res) <- pred_name
  r_res
}

# Core predictor: build full env stack for a given month + LC raster
.build_env_stack <- function(m_num, lc_raster) {
  topo_res <- .safe_resample(topography, "topography")
  if (is.null(topo_res)) return(NULL)
  lc_res <- .safe_resample(lc_raster, "LC")
  if (is.null(lc_res)) return(NULL)
  ls_res <- .safe_resample(ruminant_density, "livestock")
  if (!is.null(ls_res)) names(ls_res) <- "ruminant_density"
  
  wr <- tryCatch(monthly_weather_cache[[as.integer(m_num)]],
                 error=function(e) NULL)
  if (is.null(wr)) return(NULL)
  wr_res <- .safe_resample(wr, "weather")
  if (is.null(wr_res)) return(NULL)
  
  base_stack <- topo_res
  if (!is.null(lc_res))  base_stack <- c(base_stack, lc_res)
  if (!is.null(ls_res))  base_stack <- c(base_stack, ls_res)
  if (!is.null(wr_res))  base_stack <- c(base_stack, wr_res)  # lag-0 climate
  
  for (pred in predictor_cols) {
    if (!grepl("_lag[0-9]+$", pred)) next        # only discrete-lag predictors
    if (pred %in% names(base_stack)) next
    lag_r <- .build_lag_raster(pred, m_num)
    if (!is.null(lag_r)) base_stack <- c(base_stack, lag_r)
  }
  base_stack
}

# Predict ensemble from env stack — returns SpatRaster or NULL
.predict_from_stack <- function(env_stack, label = "") {
  avail_preds <- intersect(predictor_cols, names(env_stack))
  miss_preds  <- setdiff(predictor_cols, names(env_stack))
  if (length(miss_preds) > 0L)
    cat(sprintf("    [WARN] %s missing %d predictors: %s\n",
                label, length(miss_preds),
                paste(head(miss_preds, 5), collapse=", ")))
  if (length(avail_preds) == 0L) return(NULL)
  
  env_df   <- as.data.frame(
    terra::values(env_stack[[avail_preds]], mat=TRUE, na.rm=FALSE))
  complete <- complete.cases(env_df)
  if (sum(complete) == 0L) return(NULL)
  
  pm <- as.matrix(env_df[complete, , drop=FALSE])
  storage.mode(pm) <- "numeric"
  pd <- as.data.frame(pm)
  
  model_preds <- list()
  if (models_available["RF"]) tryCatch({
    model_preds[["RF"]] <- as.numeric(
      predict(final_rf, pd, type="prob")[,"1"])
  }, error=function(e) cat(sprintf("    RF failed: %s\n", e$message)))
  
  if (models_available["XGBoost"]) tryCatch({
    model_preds[["XGBoost"]] <- as.numeric(
      predict(final_xgb, xgboost::xgb.DMatrix(data=pm)))
  }, error=function(e) cat(sprintf("    XGB failed: %s\n", e$message)))
  
  if (models_available["BRT"]) tryCatch({
    bv    <- if (!is.null(final_brt$var.names)) final_brt$var.names else
      names(final_brt$contributions)
    bv_ok <- intersect(bv, colnames(pd))
    model_preds[["BRT"]] <- as.numeric(
      predict(final_brt, newdata=pd[,bv_ok,drop=FALSE],
              n.trees=final_brt$gbm.call$best.trees, type="response"))
  }, error=function(e) cat(sprintf("    BRT failed: %s\n", e$message)))
  
  avail <- names(model_preds)[!sapply(model_preds, function(p) all(is.na(p)))]
  if (length(avail) == 0L) return(NULL)
  
  w_use <- softmax_w_aligned[intersect(names(softmax_w_aligned), avail)]
  w_use <- w_use / sum(w_use)
  mat   <- do.call(cbind, model_preds[names(w_use)])
  ens_v <- pmax(0, pmin(1, as.numeric(mat %*% w_use)))
  
  preds_full          <- rep(NA_real_, nrow(env_df))
  preds_full[complete] <- ens_v
  r_out               <- topography[[1L]]
  terra::values(r_out) <- preds_full
  r_out               <- .mask_water(r_out)   # blank lakes (full mask)
  r_out
}

# PNG save helper
.save_map_attr <- function(r, path, title, colors, zlim = c(0,1)) {
  tryCatch({
    png(path, width=10, height=8, units="in", res=300)
    terra::plot(r, col=colors, range=zlim,
                main=title, xlab="Longitude", ylab="Latitude",
                legend="bottomright", mar=c(3.1,3.1,2.1,1.5),
                cex.main = MAP_CEX_MAIN,
                plg = list(cex = MAP_LEG_CEX),
                pax = list(cex.axis = MAP_AXIS_CEX))
    dev.off()
    cat(sprintf("    [OK] %s\n", basename(path)))
  }, error=function(e) {
    if (dev.cur() > 1L) dev.off()
    cat(sprintf("    [FAIL] %s — %s\n", basename(path), e$message))
  })
}

risk_pal   <- colorRampPalette(c(
  "#00FF00","#7FFF00","#FFFF00","#FFD700","#FFA500",
  "#FF7F00","#FF4500","#FF0000","#DC143C","#8B0000"))(100)
diff_pal   <- colorRampPalette(c(
  "#2166AC","#4393C3","#92C5DE","#D1E5F0","#FFFFFF",
  "#FDDBC7","#F4A582","#D6604D","#B2182B"))(100)

# ── Reference month (July preferred) ─────────────────────────────────────────
valid_wx  <- which(!sapply(monthly_weather_cache, is.null))
ref_month <- if (7L %in% valid_wx) 7L else valid_wx[1L]
cat(sprintf("Reference month     : %s\n\n", month.name[ref_month]))

lc_A <- annual_lc_cache[[LC_ATTR_YEAR_A]]
lc_B <- annual_lc_cache[[LC_ATTR_YEAR_B]]

# ══════════════════════════════════════════════════════════════════════════════
# 2.14.1  BASELINE (YEAR A) AND FULL (YEAR B) SUITABILITY
# ══════════════════════════════════════════════════════════════════════════════
cat(sprintf("=== Building baseline (%s) suitability ===\n", LC_ATTR_YEAR_A))
stack_A  <- .build_env_stack(ref_month, lc_A)
suit_A   <- if (!is.null(stack_A))
  .predict_from_stack(stack_A, LC_ATTR_YEAR_A) else NULL

cat(sprintf("=== Building full (%s) suitability ===\n", LC_ATTR_YEAR_B))
stack_B  <- .build_env_stack(ref_month, lc_B)
suit_B   <- if (!is.null(stack_B))
  .predict_from_stack(stack_B, LC_ATTR_YEAR_B) else NULL

if (is.null(suit_A)) stop("Baseline suitability map failed — cannot proceed.")
if (is.null(suit_B)) stop("Full suitability map failed — cannot proceed.")

mean_A <- mean(terra::values(suit_A, mat=FALSE), na.rm=TRUE)
mean_B <- mean(terra::values(suit_B, mat=FALSE), na.rm=TRUE)
cat(sprintf("\nBaseline (%s) mean suitability : %.4f\n", LC_ATTR_YEAR_A, mean_A))
cat(sprintf("Full     (%s) mean suitability : %.4f\n", LC_ATTR_YEAR_B, mean_B))
cat(sprintf("Overall change                 : %+.4f\n\n",  mean_B - mean_A))

names(suit_A) <- sprintf("suitability_%s", LC_ATTR_YEAR_A)
names(suit_B) <- sprintf("suitability_%s", LC_ATTR_YEAR_B)

.save_map_attr(suit_A,
               file.path(attr_dir, sprintf("baseline_%s_suitability.png",
                                           LC_ATTR_YEAR_A)),
               sprintf("Baseline Suitability — %s", LC_ATTR_YEAR_A),
               risk_pal)
.save_map_attr(suit_B,
               file.path(attr_dir, sprintf("full_%s_suitability.png",
                                           LC_ATTR_YEAR_B)),
               sprintf("Full Suitability — %s", LC_ATTR_YEAR_B),
               risk_pal)

# Overall change map
overall_change        <- suit_B - suit_A
names(overall_change) <- "suitability_change"
change_vals           <- na.omit(terra::values(overall_change, mat=FALSE))
max_abs_chg           <- max(abs(change_vals), na.rm=TRUE)
if (max_abs_chg == 0) max_abs_chg <- 0.01

.save_map_attr(overall_change,
               file.path(attr_dir,
                         sprintf("overall_change_%s_minus_%s.png",
                                 LC_ATTR_YEAR_B, LC_ATTR_YEAR_A)),
               sprintf("Suitability Change: %s minus %s\n(positive = increased risk)",
                       LC_ATTR_YEAR_B, LC_ATTR_YEAR_A),
               diff_pal,
               zlim = c(-max_abs_chg, max_abs_chg))

# ══════════════════════════════════════════════════════════════════════════════
# 2.14.2  PER-VARIABLE LC ATTRIBUTION (SWAP METHOD)
# Swap one LC variable at a time from Year A to Year B value,
# re-predict, attribution = swap_result - baseline
# ══════════════════════════════════════════════════════════════════════════════
cat("=== Per-variable LC attribution (swap method) ===\n\n")
attribution_results <- list()

for (lc_var in lc_pred_vars) {
  cat(sprintf("  Swapping %s ...", lc_var))
  
  tryCatch({
    # Build a hybrid LC: Year A base, Year B value for this one variable
    lc_hybrid <- lc_A
    if (lc_var %in% names(lc_B)) {
      lc_hybrid[[lc_var]] <- tryCatch(
        terra::resample(lc_B[[lc_var]], lc_A, method="bilinear"),
        error = function(e) lc_A[[lc_var]])
    } else {
      cat(sprintf(" [SKIP — not in lc_B]\n")); next
    }
    
    stack_swap  <- .build_env_stack(ref_month, lc_hybrid)
    suit_swap   <- if (!is.null(stack_swap))
      .predict_from_stack(stack_swap, lc_var) else NULL
    
    if (is.null(suit_swap)) {
      cat(" [FAIL — prediction returned NULL]\n"); next
    }
    
    attr_r        <- suit_swap - suit_A
    names(attr_r) <- sprintf("attribution_%s", lc_var)
    
    attr_vals <- na.omit(terra::values(attr_r, mat=FALSE))
    lbl_v     <- feature_labels[lc_var]
    lbl       <- if (!is.na(lbl_v) && nzchar(lbl_v)) lbl_v else lc_var
    
    stats <- data.frame(
      variable              = lc_var,
      label                 = lbl,
      mean_contribution     = round(mean(attr_vals),    5),
      mean_abs_contribution = round(mean(abs(attr_vals)), 5),
      max_increase          = round(max(attr_vals),     5),
      min_decrease          = round(min(attr_vals),     5),
      pixels_increased      = sum(attr_vals > 0.001),
      pixels_decreased      = sum(attr_vals < -0.001),
      pixels_unchanged      = sum(abs(attr_vals) <= 0.001),
      stringsAsFactors      = FALSE)
    
    attribution_results[[lc_var]] <- list(raster = attr_r, stats = stats)
    
    # Save attribution map
    max_abs_attr <- max(abs(attr_vals), na.rm=TRUE)
    if (max_abs_attr == 0) max_abs_attr <- 0.01
    .save_map_attr(attr_r,
                   file.path(attr_maps_dir,
                             sprintf("%s_attribution.png", lc_var)),
                   sprintf("LC Attribution — %s\n(%s → %s)",
                           lbl, LC_ATTR_YEAR_A, LC_ATTR_YEAR_B),
                   diff_pal,
                   zlim = c(-max_abs_attr, max_abs_attr))
    
    cat(sprintf(" mean contribution = %+.5f\n",
                stats$mean_contribution))
  }, error = function(e)
    cat(sprintf(" [ERROR: %s]\n", e$message)))
}

cat(sprintf("\nAttribution complete: %d / %d LC variables\n\n",
            length(attribution_results), length(lc_pred_vars)))

# ── Attribution statistics table ─────────────────────────────────────────────
if (length(attribution_results) > 0L) {
  attr_stats <- do.call(rbind, lapply(attribution_results,
                                      function(x) x$stats))
  attr_stats <- attr_stats[order(-attr_stats$mean_abs_contribution), ]
  attr_stats$rank <- seq_len(nrow(attr_stats))
  
  write.csv(attr_stats,
            file.path(dir_tables, "lc_attribution_statistics.csv"),
            row.names = FALSE)
  cat("Attribution statistics saved.\n")
  cat("Top contributions:\n")
  print(head(attr_stats[, c("rank","variable","label",
                            "mean_contribution",
                            "mean_abs_contribution")], 10))
  cat("\n")
  
  # ── Attribution ranking bar chart ───────────────────────────────────────
  tryCatch({
    attr_stats$label_f <- factor(
      attr_stats$label,
      levels = attr_stats$label[order(attr_stats$mean_abs_contribution)])
    attr_stats$direction <- ifelse(
      attr_stats$mean_contribution >= 0, "Increased Risk", "Decreased Risk")
    
    p_rank <- ggplot2::ggplot(
      attr_stats,
      ggplot2::aes(x = mean_contribution, y = label_f,
                   fill = direction)) +
      ggplot2::geom_col(width = 0.7) +
      ggplot2::geom_vline(xintercept = 0, colour = "grey30",
                          linewidth = 0.6) +
      ggplot2::scale_fill_manual(
        values = c("Increased Risk"  = "#E74C3C",
                   "Decreased Risk"  = "#3498DB"),
        name = NULL) +
      ggplot2::labs(
        title    = "Land Cover Change Attribution",
        subtitle = sprintf(
          "Mean suitability contribution per LC variable | %s → %s",
          LC_ATTR_YEAR_A, LC_ATTR_YEAR_B),
        x = "Mean contribution to suitability change",
        y = NULL) +
      ggplot2::theme_minimal(base_size = 11) +
      ggplot2::theme(
        plot.title    = ggplot2::element_text(face = "bold"),
        plot.subtitle = ggplot2::element_text(colour = "grey45", size = 9),
        legend.position = "bottom")
    
    ggplot2::ggsave(
      file.path(dir_figures, "lc_attribution_ranking.png"),
      p_rank, width = 9,
      height = max(5, nrow(attr_stats) * 0.45),
      dpi = 300, bg = "white")
    cat("Attribution ranking plot saved.\n")
  }, error = function(e)
    cat(sprintf("Attribution ranking plot failed: %s\n", e$message)))
  
  # ── National summary comparison bar ─────────────────────────────────────
  tryCatch({
    summary_df <- data.frame(
      scenario    = c(sprintf("Baseline (%s)", LC_ATTR_YEAR_A),
                      sprintf("Full (%s)",     LC_ATTR_YEAR_B)),
      suitability = c(mean_A, mean_B),
      fill_col    = c("#3498DB","#E74C3C"),
      stringsAsFactors = FALSE)
    summary_df$scenario <- factor(summary_df$scenario,
                                  levels = summary_df$scenario)
    
    p_sum <- ggplot2::ggplot(
      summary_df,
      ggplot2::aes(x = scenario, y = suitability,
                   fill = scenario)) +
      ggplot2::geom_col(width = 0.5) +
      ggplot2::geom_text(
        ggplot2::aes(label = sprintf("%.4f", suitability)),
        vjust = -0.4, size = 4) +
      ggplot2::scale_fill_manual(
        values = setNames(summary_df$fill_col, summary_df$scenario)) +
      ggplot2::ylim(0, max(summary_df$suitability) * 1.15) +
      ggplot2::labs(
        title    = "National Mean Suitability — Baseline vs Full",
        subtitle = sprintf("Overall change: %+.4f", mean_B - mean_A),
        x = NULL, y = "Mean Suitability") +
      ggplot2::theme_minimal(base_size = 11) +
      ggplot2::theme(
        plot.title      = ggplot2::element_text(face = "bold"),
        legend.position = "none")
    
    ggplot2::ggsave(
      file.path(dir_figures, "lc_attribution_national_summary.png"),
      p_sum, width = 6, height = 5, dpi = 300, bg = "white")
    cat("National summary plot saved.\n")
  }, error = function(e)
    cat(sprintf("National summary plot failed: %s\n", e$message)))
  
} else {
  cat("No attribution results — writing placeholder CSV.\n")
  write.csv(
    data.frame(note = sprintf(
      "No LC attribution results — all variables failed. %s → %s",
      LC_ATTR_YEAR_A, LC_ATTR_YEAR_B)),
    file.path(dir_tables, "lc_attribution_statistics.csv"),
    row.names = FALSE)
}

# ── Runtime summary ───────────────────────────────────────────────────────────
cat(sprintf("\n── Section 2.14 output summary ─────────────────────────\n"))
cat(sprintf("  maps/lc_attribution/baseline_%s_suitability.png\n",
            LC_ATTR_YEAR_A))
cat(sprintf("  maps/lc_attribution/full_%s_suitability.png\n",
            LC_ATTR_YEAR_B))
cat(sprintf("  maps/lc_attribution/overall_change_*.png\n"))
cat(sprintf("  maps/lc_attribution/lc_attribution_maps/ : %d variable maps\n",
            length(attribution_results)))
cat(sprintf("  figures/lc_attribution_ranking.png\n"))
cat(sprintf("  figures/lc_attribution_national_summary.png\n"))
cat(sprintf("  tables/lc_attribution_statistics.csv\n"))
cat(sprintf("────────────────────────────────────────────────────────\n\n"))

.log(sprintf("Section 2.14 complete — LC attribution %s→%s, %d variables",
             LC_ATTR_YEAR_A, LC_ATTR_YEAR_B, length(attribution_results)))

cat("===================================================\n")
cat("SECTION 2.14 COMPLETE\n")
cat("Proceed to section_2_15_kde.R\n")
cat("===================================================\n\n")



#new temporal transferability
#new temporal transferability
############################################
# SECTION 2.7a-g — TEMPORAL TRANSFERABILITY
#                  DATA PREPARATION
#
# Uses pseudo_data_all from Section 1.7
# (which now has occurrence_id column).
# NO new PA generation — splits existing
# PAs by their linked occurrence's period.
#
# Each occurrence owns exactly PA_RATIO PAs
# via random assignment in Section 1.7.
# Training PAs = PAs linked to training
# occurrences (<=June 2023).
# Test PAs     = PAs linked to test
# occurrences (July 2023-Dec 2024).
#
# EDIT (DLNM retired → direct lags):
#   - dlnm_weights_list / compute_lwi removed from
#     requirements; the DLNM weight-verification block
#     and tt_dynamic_vars are gone.
#   - TT_PREDICTOR_COLS now uses the direct lag columns
#     instead of the *_lwi indices.
#   - Subsection 2.7d (LWI construction) removed — the
#     raw lag columns already travel in tt_train_combined
#     / tt_test_combined via the temporal split of
#     sdm_points_df / pseudo_data_all (Sections 1.5/1.7).
#     2.7d is now a verify-and-save step.
#
# REQUIRES:
#   sdm_points_df       — thinned presences
#                         with occurrence_id + raw lags
#   pseudo_data_all     — from Section 1.7
#                         with occurrence_id + raw lags
#   topography,
#   N_CV_FOLDS, CV_BLOCK_SIZE_M,
#   PA_RATIO, GLOBAL_SEED,
#   output_dir, .log
#
# PRODUCES:
#   tt_train_presences, tt_test_presences,
#   tt_train_pa_data,   tt_test_pa_data,
#   tt_train_combined,  tt_test_combined
#   (raw lag columns + fold)
############################################

cat("=======================================================\n")
cat("SECTION 2.7a-g — TEMPORAL TRANSFERABILITY DATA PREP\n")
cat("=======================================================\n\n")

# ── Package checks ────────────────────────────────────────────────────────────
required_pkgs <- c("sf", "terra", "dplyr", "blockCV")
missing_pkgs  <- required_pkgs[
  !sapply(required_pkgs,
          function(p) requireNamespace(p, quietly = TRUE))]
if (length(missing_pkgs) > 0L)
  stop(paste("Install:", paste(missing_pkgs, collapse = ", ")))

# ── Required objects ──────────────────────────────────────────────────────────
required_objects <- c(
  "sdm_points_df", "pseudo_data_all",
  "topography", "N_CV_FOLDS", "CV_BLOCK_SIZE_M",
  "PA_RATIO", "GLOBAL_SEED", "output_dir", ".log"
)
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Section 2.7 — missing:",
             paste(missing_obj, collapse = ", ")))

# ── Verify occurrence_id exists in both objects ───────────────────────────────
if (!"occurrence_id" %in% names(sdm_points_df))
  stop(paste("occurrence_id missing from sdm_points_df.",
             "Re-run Section 1.7 (revised version) first."))
if (!"occurrence_id" %in% names(pseudo_data_all))
  stop(paste("occurrence_id missing from pseudo_data_all.",
             "Re-run Section 1.7 (revised version) first."))

# ── Predictor set (direct lags) ──────────────────────────────────────────────
# Replaces the retired *_lwi indices with the discrete lag columns.
# tmean has no lag family (it was never in LAG_VARS), so it is dropped here.
# NOTE: ideally this should match the locked predictor_cols from 2.1b so the
# temporal test validates exactly the spatial model — see flag at delivery.
TT_PREDICTOR_COLS <- c(
  "slope_deg",
  "lc_grassland", "lc_savanna", "lc_cropland_natural_mosaic",
  "lc_urban", "lc_cropland", "lc_permanent_wetland",
  "precip_lag1", "precip_lag2", "precip_lag3",
  "ndvi_lag1",   "ndvi_lag2",   "ndvi_lag3",
  "mndwi_lag1",  "mndwi_lag2",  "mndwi_lag3",
  "tmin_c_lag1", "tmin_c_lag2", "tmin_c_lag3"
)

# ── Output directory ──────────────────────────────────────────────────────────
tt_dir <- file.path(output_dir, "temporal_transferability")
if (!dir.exists(tt_dir)) dir.create(tt_dir, recursive = TRUE)

TT_TRAIN_END_YEAR   <- 2023L
TT_TRAIN_END_MONTH  <- 6L
TT_TEST_START_YEAR  <- 2023L
TT_TEST_START_MONTH <- 7L

cat(sprintf("Training period : 2013 - June %d\n",      TT_TRAIN_END_YEAR))
cat(sprintf("Testing period  : July %d - Dec 2024\n\n", TT_TEST_START_YEAR))


############################################
# 2.7a — TEMPORAL SPLIT OF PRESENCES
############################################

cat("-------------------------------------------------------\n")
cat("2.7a  TEMPORAL SPLIT OF PRESENCES\n")
cat("-------------------------------------------------------\n\n")

sdm_tmp           <- sdm_points_df
sdm_tmp$year      <- as.integer(sdm_tmp$year)
sdm_tmp$month_num <- as.integer(sdm_tmp$month_num)
sdm_tmp           <- sdm_tmp[!is.na(sdm_tmp$year) &
                               !is.na(sdm_tmp$month_num), ]

train_flag <- (sdm_tmp$year < TT_TRAIN_END_YEAR) |
  (sdm_tmp$year == TT_TRAIN_END_YEAR &
     sdm_tmp$month_num <= TT_TRAIN_END_MONTH)
test_flag  <- (sdm_tmp$year == TT_TEST_START_YEAR &
                 sdm_tmp$month_num >= TT_TEST_START_MONTH) |
  (sdm_tmp$year == 2024L)

tt_train_presences <- sdm_tmp[train_flag, ]
tt_test_presences  <- sdm_tmp[test_flag,  ]

# Collect occurrence_ids for each period
train_occ_ids <- tt_train_presences$occurrence_id
test_occ_ids  <- tt_test_presences$occurrence_id

cat(sprintf("Total presences   : %d\n", nrow(sdm_tmp)))
cat(sprintf("Training          : %d (occ IDs: %d to %d)\n",
            nrow(tt_train_presences),
            min(train_occ_ids), max(train_occ_ids)))
cat(sprintf("Testing           : %d (occ IDs: %d to %d)\n",
            nrow(tt_test_presences),
            min(test_occ_ids), max(test_occ_ids)))
cat(sprintf("Unassigned        : %d\n\n",
            nrow(sdm_tmp) - sum(train_flag) - sum(test_flag)))

if (nrow(tt_train_presences) < 20L)
  stop("Fewer than 20 training presences.")
if (nrow(tt_test_presences) < 5L)
  warning("Fewer than 5 test presences — metrics may be unstable.")

write.csv(tt_train_presences,
          file.path(tt_dir, "tt_train_presences.csv"), row.names = FALSE)
write.csv(tt_test_presences,
          file.path(tt_dir, "tt_test_presences.csv"),  row.names = FALSE)

.log("2.7a complete")
cat("2.7a complete.\n\n")


############################################
# 2.7b — SPLIT PAs BY OCCURRENCE_ID
#
# No new PA generation.
# Uses pseudo_data_all from Section 1.7.
# Training PAs = linked to training occ IDs
# Test PAs     = linked to test occ IDs
############################################

cat("-------------------------------------------------------\n")
cat("2.7b  SPLIT EXISTING PAs BY OCCURRENCE_ID\n")
cat("-------------------------------------------------------\n\n")

# Split pseudo_data_all by occurrence_id
tt_train_pa_data <- pseudo_data_all[
  pseudo_data_all$occurrence_id %in% train_occ_ids, ]
tt_test_pa_data  <- pseudo_data_all[
  pseudo_data_all$occurrence_id %in% test_occ_ids,  ]

cat(sprintf("Total PAs available   : %d\n", nrow(pseudo_data_all)))
cat(sprintf("Training PAs          : %d\n", nrow(tt_train_pa_data)))
cat(sprintf("Test PAs              : %d\n", nrow(tt_test_pa_data)))
cat(sprintf("Unassigned PAs        : %d\n\n",
            nrow(pseudo_data_all) -
              nrow(tt_train_pa_data) -
              nrow(tt_test_pa_data)))

# Report achieved ratios
train_ratio <- nrow(tt_train_pa_data) / nrow(tt_train_presences)
test_ratio  <- nrow(tt_test_pa_data)  / nrow(tt_test_presences)
cat(sprintf("Training ratio  1:%.2f (target 1:%d)\n", train_ratio, PA_RATIO))
cat(sprintf("Test ratio      1:%.2f (target 1:%d)\n\n", test_ratio,  PA_RATIO))

# Warn if ratio is far off
if (train_ratio < PA_RATIO * 0.8)
  warning(sprintf(
    "Training PA ratio (1:%.2f) is substantially below target (1:%d).\n",
    train_ratio, PA_RATIO))
if (test_ratio < PA_RATIO * 0.8)
  warning(sprintf(
    "Test PA ratio (1:%.2f) is substantially below target (1:%d).\n",
    test_ratio, PA_RATIO))

# Verify year distribution of PAs matches their assigned period
cat("Year distribution of training PAs:\n")
print(table(tt_train_pa_data$year))
cat("\nYear distribution of test PAs:\n")
print(table(tt_test_pa_data$year))
cat("\n")

write.csv(tt_train_pa_data,
          file.path(tt_dir, "tt_train_pa_data.csv"), row.names = FALSE)
write.csv(tt_test_pa_data,
          file.path(tt_dir, "tt_test_pa_data.csv"),  row.names = FALSE)

.log("2.7b complete")
cat("2.7b complete.\n\n")


############################################
# 2.7c — DATA COMBINATION & SPATIAL CV
############################################

cat("-------------------------------------------------------\n")
cat("2.7c  DATA COMBINATION & SPATIAL CV\n")
cat("-------------------------------------------------------\n\n")

# Ensure pa column is correct
tt_train_presences_c      <- tt_train_presences
tt_train_presences_c$pa   <- 1L
tt_test_presences_c       <- tt_test_presences
tt_test_presences_c$pa    <- 1L
tt_train_pa_data$pa       <- 0L
tt_test_pa_data$pa        <- 0L

# Align columns — keep only shared columns
train_common <- intersect(names(tt_train_presences_c),
                          names(tt_train_pa_data))
test_common  <- intersect(names(tt_test_presences_c),
                          names(tt_test_pa_data))

tt_train_data <- rbind(
  tt_train_presences_c[, train_common],
  tt_train_pa_data[,    train_common])
tt_test_data  <- rbind(
  tt_test_presences_c[, test_common],
  tt_test_pa_data[,    test_common])

cat(sprintf("  TRAIN: %d pres + %d abs = %d total\n",
            sum(tt_train_data$pa == 1L),
            sum(tt_train_data$pa == 0L),
            nrow(tt_train_data)))
cat(sprintf("  TEST : %d pres + %d abs = %d total\n\n",
            sum(tt_test_data$pa == 1L),
            sum(tt_test_data$pa == 0L),
            nrow(tt_test_data)))

# Spatial CV on training data only
cat("  Fitting spatial CV on training data...\n")

tt_train_sf <- sf::st_as_sf(tt_train_data,
                            coords = c("lon","lat"), crs = 4326L)

tryCatch({
  cv <- blockCV::cv_spatial(
    x         = tt_train_sf,
    column    = "pa",
    r         = topography[[1L]],
    size      = CV_BLOCK_SIZE_M,
    k         = N_CV_FOLDS,
    hexagon   = FALSE,
    selection = "random",
    progress  = FALSE,
    plot      = FALSE)
  tt_train_sf$fold <- if ("folds_ids" %in% names(cv)) cv$folds_ids
  else cv$folds
  cat("  Spatial CV folds assigned.\n")
}, error = function(e) {
  warning(sprintf("cv_spatial failed — random folds: %s", e$message))
  tt_train_sf$fold <<- sample(rep(1L:N_CV_FOLDS,
                                  length.out = nrow(tt_train_sf)))
})

coords_tr          <- sf::st_coordinates(tt_train_sf)
tt_train_data$lon  <- coords_tr[, 1L]
tt_train_data$lat  <- coords_tr[, 2L]
tt_train_data$fold <- as.integer(tt_train_sf$fold)
tt_train_combined  <- tt_train_data[!is.na(tt_train_data$fold), ]
tt_test_combined   <- tt_test_data

cat(sprintf("\n  tt_train_combined: %d rows, %d folds\n",
            nrow(tt_train_combined), N_CV_FOLDS))
for (f in seq_len(N_CV_FOLDS)) {
  fd <- tt_train_combined[tt_train_combined$fold == f, ]
  cat(sprintf("    Fold %d: %d pres, %d abs\n",
              f, sum(fd$pa == 1L), sum(fd$pa == 0L)))
}
cat(sprintf("\n  tt_test_combined : %d rows (pres=%d, abs=%d)\n\n",
            nrow(tt_test_combined),
            sum(tt_test_combined$pa == 1L),
            sum(tt_test_combined$pa == 0L)))

.log("2.7c complete")
cat("2.7c complete.\n\n")


############################################
# 2.7d — VERIFY PREDICTORS & SAVE
#
# LWI construction removed. The raw lag columns
# already travel in tt_train_combined and
# tt_test_combined via the temporal split of
# sdm_points_df / pseudo_data_all (Sections 1.5/1.7).
############################################

cat("-------------------------------------------------------\n")
cat("2.7d  VERIFY PREDICTORS & SAVE\n")
cat("-------------------------------------------------------\n\n")

# Verify all predictor cols present in both datasets
cat("Checking TT_PREDICTOR_COLS in both datasets...\n")
for (ds_label in c("TRAIN","TEST")) {
  df   <- if (ds_label == "TRAIN") tt_train_combined else tt_test_combined
  miss <- TT_PREDICTOR_COLS[!TT_PREDICTOR_COLS %in% names(df)]
  if (length(miss) > 0L)
    stop(sprintf("[%s] Predictor cols missing: %s",
                 ds_label, paste(miss, collapse = ", ")))
  cat(sprintf("  [%s] All %d predictors present.\n",
              ds_label, length(TT_PREDICTOR_COLS)))
}
cat("\n")

# Save combined datasets
saveRDS(tt_train_combined,
        file.path(tt_dir, "tt_train_combined.rds"))
write.csv(tt_train_combined,
          file.path(tt_dir, "tt_train_combined.csv"), row.names = FALSE)
saveRDS(tt_test_combined,
        file.path(tt_dir, "tt_test_combined.rds"))
write.csv(tt_test_combined,
          file.path(tt_dir, "tt_test_combined.csv"),  row.names = FALSE)

# Assign to global environment
for (obj in c("tt_train_presences", "tt_test_presences",
              "tt_train_pa_data",   "tt_test_pa_data",
              "tt_train_combined",  "tt_test_combined",
              "TT_PREDICTOR_COLS")) {
  assign(obj, get(obj), envir = .GlobalEnv)
}

.log("Section 2.7a-d complete")

cat("=======================================================\n")
cat("SECTION 2.7a-d COMPLETE\n")
cat("=======================================================\n\n")
cat(sprintf("tt_train_combined : %d rows x %d cols (raw lags + fold)\n",
            nrow(tt_train_combined), ncol(tt_train_combined)))
cat(sprintf("  Presence: %d  |  Absence: %d\n",
            sum(tt_train_combined$pa == 1L),
            sum(tt_train_combined$pa == 0L)))
cat(sprintf("\ntt_test_combined  : %d rows x %d cols (raw lags)\n",
            nrow(tt_test_combined), ncol(tt_test_combined)))
cat(sprintf("  Presence: %d  |  Absence: %d\n",
            sum(tt_test_combined$pa == 1L),
            sum(tt_test_combined$pa == 0L)))
cat(sprintf("\nSaved to: %s\n", tt_dir))
cat("\nProceed to section_2_7h_n_tt_modelling.R\n\n")

cat("Files in tt_dir:\n")
print(list.files(tt_dir))




############################################
# SECTION 2.7h-n — TEMPORAL TRANSFERABILITY
#                  MODELLING & EVALUATION
#
# Continues from section_2_7_temporal_
# transferability.R (2.7a-g)
#
# EDIT (DLNM retired → direct lags):
#   - Only change is tt_feature_labels in 2.7m,
#     now labelling the direct lag predictors
#     instead of the retired *_lwi indices.
#     Everything else is model-agnostic and
#     unchanged.
#
# REQUIRES (from 2.7a-g):
#   tt_train_combined, tt_test_combined,
#   TT_PREDICTOR_COLS
#
# REQUIRES (from main pipeline):
#   N_CV_FOLDS, GLOBAL_SEED,
#   output_dir, dir_figures, dir_tables,
#   dir_models, dir_validation, .log
#
# PRODUCES:
#   tt_X_train, tt_y_train, tt_X_test,
#   tt_y_test, tt_cv_folds,
#   tt_best_rf, tt_best_xgb,
#   tt_best_brt_params,
#   tt_final_rf, tt_final_xgb,
#   tt_final_brt, tt_softmax_w,
#   Evaluation tables, SHAP plots, PDPs
############################################

cat("=======================================================\n")
cat("SECTION 2.7h-n — TEMPORAL TRANSFERABILITY MODELLING\n")
cat("=======================================================\n\n")

# ── Package checks ────────────────────────────────────────────────────────────
required_pkgs <- c("randomForest", "xgboost", "dismo", "gbm",
                   "pROC", "rBayesianOptimization",
                   "ggplot2", "ggbeeswarm", "patchwork", "pdp")
missing_pkgs  <- required_pkgs[
  !sapply(required_pkgs,
          function(p) requireNamespace(p, quietly = TRUE))]
if (length(missing_pkgs) > 0L)
  stop(paste("Install required packages:",
             paste(missing_pkgs, collapse = ", ")))

# ── Required objects ──────────────────────────────────────────────────────────
required_objects <- c(
  "tt_train_combined", "tt_test_combined", "TT_PREDICTOR_COLS",
  "N_CV_FOLDS", "GLOBAL_SEED",
  "output_dir", "dir_figures", "dir_tables",
  "dir_models", "dir_validation", ".log"
)
missing_obj <- required_objects[!sapply(required_objects, exists)]
if (length(missing_obj) > 0L)
  stop(paste("Section 2.7h — missing:",
             paste(missing_obj, collapse = ", ")))

tt_dir <- file.path(output_dir, "temporal_transferability")
if (!dir.exists(tt_dir)) dir.create(tt_dir, recursive = TRUE)

set.seed(GLOBAL_SEED)


############################################
# METRIC HELPER
############################################

.tt_calc_metrics <- function(obs, prob, thresh = 0.5) {
  obs  <- as.integer(obs)
  pred <- as.integer(prob >= thresh)
  tp   <- sum(pred == 1L & obs == 1L)
  tn   <- sum(pred == 0L & obs == 0L)
  fp   <- sum(pred == 1L & obs == 0L)
  fn   <- sum(pred == 0L & obs == 1L)
  sens <- if ((tp + fn) > 0L) tp / (tp + fn) else NA_real_
  spec <- if ((tn + fp) > 0L) tn / (tn + fp) else NA_real_
  prec <- if ((tp + fp) > 0L) tp / (tp + fp) else NA_real_
  f1   <- if (!is.na(prec) && !is.na(sens) && (prec + sens) > 0)
    2 * prec * sens / (prec + sens) else NA_real_
  tss  <- if (!is.na(sens) && !is.na(spec)) sens + spec - 1 else NA_real_
  po   <- (tp + tn) / length(obs)
  pe   <- ((tp + fp) * (tp + fn) + (tn + fp) * (tn + fn)) / length(obs)^2
  kap  <- if (pe < 1) (po - pe) / (1 - pe) else NA_real_
  auc  <- tryCatch(
    as.numeric(pROC::auc(pROC::roc(obs, prob, quiet = TRUE))),
    error = function(e) NA_real_)
  brier <- mean((prob - obs)^2, na.rm = TRUE)
  data.frame(AUC       = round(auc,   3),
             TSS       = round(tss,   3),
             Kappa     = round(kap,   3),
             Sens      = round(sens,  3),
             Spec      = round(spec,  3),
             F1        = round(f1,    3),
             Brier     = round(brier, 3))
}

assign(".tt_calc_metrics", .tt_calc_metrics, envir = .GlobalEnv)


############################################
# 2.7h — BUILD MODEL MATRICES
############################################

cat("-------------------------------------------------------\n")
cat("2.7h  BUILD MODEL MATRICES\n")
cat("-------------------------------------------------------\n\n")

# Verify all predictors present
miss_tr <- TT_PREDICTOR_COLS[!TT_PREDICTOR_COLS %in% names(tt_train_combined)]
miss_te <- TT_PREDICTOR_COLS[!TT_PREDICTOR_COLS %in% names(tt_test_combined)]
if (length(miss_tr) > 0L)
  stop(paste("Missing from tt_train_combined:",
             paste(miss_tr, collapse = ", ")))
if (length(miss_te) > 0L)
  stop(paste("Missing from tt_test_combined:",
             paste(miss_te, collapse = ", ")))

tt_X_train <- as.matrix(tt_train_combined[, TT_PREDICTOR_COLS, drop = FALSE])
tt_X_test  <- as.matrix(tt_test_combined[,  TT_PREDICTOR_COLS, drop = FALSE])
storage.mode(tt_X_train) <- "numeric"
storage.mode(tt_X_test)  <- "numeric"

tt_y_train   <- factor(tt_train_combined$pa, levels = c(0L, 1L))
tt_y_test    <- factor(tt_test_combined$pa,  levels = c(0L, 1L))
tt_yn_train  <- as.integer(tt_train_combined$pa)
tt_yn_test   <- as.integer(tt_test_combined$pa)

# Remove any NA rows from train
complete_tr  <- complete.cases(tt_X_train)
if (any(!complete_tr)) {
  cat(sprintf("  Removing %d rows with NA from training matrix.\n",
              sum(!complete_tr)))
  tt_X_train  <- tt_X_train[complete_tr, , drop = FALSE]
  tt_y_train  <- tt_y_train[complete_tr]
  tt_yn_train <- tt_yn_train[complete_tr]
  tt_train_combined <- tt_train_combined[complete_tr, ]
}

# Remove any NA rows from test
complete_te  <- complete.cases(tt_X_test)
if (any(!complete_te)) {
  cat(sprintf("  Removing %d rows with NA from test matrix.\n",
              sum(!complete_te)))
  tt_X_test  <- tt_X_test[complete_te, , drop = FALSE]
  tt_y_test  <- tt_y_test[complete_te]
  tt_yn_test <- tt_yn_test[complete_te]
  tt_test_combined <- tt_test_combined[complete_te, ]
}

# Build CV fold lists from fold column
tt_folds    <- as.integer(tt_train_combined$fold)
tt_cv_folds <- lapply(seq_len(N_CV_FOLDS), function(f) which(tt_folds == f))
names(tt_cv_folds) <- paste0("fold_", seq_len(N_CV_FOLDS))

p_tt <- ncol(tt_X_train)

cat(sprintf("  Train : %d rows x %d cols (pres=%d, abs=%d)\n",
            nrow(tt_X_train), p_tt,
            sum(tt_yn_train == 1L), sum(tt_yn_train == 0L)))
cat(sprintf("  Test  : %d rows x %d cols (pres=%d, abs=%d)\n",
            nrow(tt_X_test),  p_tt,
            sum(tt_yn_test == 1L),  sum(tt_yn_test == 0L)))
cat(sprintf("  CV folds: %d\n\n", N_CV_FOLDS))

.log("2.7h complete")


############################################
# 2.7i — BAYESIAN OPTIMISATION
############################################

cat("-------------------------------------------------------\n")
cat("2.7i  BAYESIAN HYPERPARAMETER OPTIMISATION\n")
cat("-------------------------------------------------------\n\n")

# ── RF ────────────────────────────────────────────────────────────────────────
cat("  Optimising RF...\n")

.tt_rf_cv <- function(ntree, mtry, nodesize, maxnodes) {
  ntree    <- max(50L,  min(1000L, round(ntree)))
  mtry     <- max(1L,   min(p_tt,  round(mtry)))
  nodesize <- max(1L,   min(20L,   round(nodesize)))
  maxnodes <- max(5L,   min(100L,  round(maxnodes)))
  aucs     <- numeric(N_CV_FOLDS)
  for (f in seq_len(N_CV_FOLDS)) {
    tr <- which(tt_folds != f)
    te <- tt_cv_folds[[f]]
    if (length(tr) < 10L || length(te) < 5L) { aucs[f] <- 0.5; next }
    tryCatch({
      m  <- randomForest::randomForest(
        x        = tt_X_train[tr, ],
        y        = tt_y_train[tr],
        ntree    = ntree, mtry = mtry,
        nodesize = nodesize, maxnodes = maxnodes,
        do.trace = FALSE)
      pp <- predict(m, tt_X_train[te, ], type = "prob")[, "1"]
      ob <- tt_yn_train[te]
      if (length(unique(ob)) < 2L) { aucs[f] <- 0.5; next }
      aucs[f] <- as.numeric(
        pROC::auc(pROC::roc(ob, pp, quiet = TRUE)))
    }, error = function(e) aucs[f] <<- 0.5)
  }
  m_auc <- mean(aucs, na.rm = TRUE)
  if (!is.finite(m_auc)) m_auc <- 0.5
  list(Score = m_auc, Pred = 0)
}

set.seed(GLOBAL_SEED)
tt_rf_bayes <- tryCatch(
  rBayesianOptimization::BayesianOptimization(
    FUN         = .tt_rf_cv,
    bounds      = list(ntree    = c(100L, 500L),
                       mtry     = c(2L, max(2L, floor(sqrt(p_tt)) + 2L)),
                       nodesize = c(1L, 10L),
                       maxnodes = c(10L, 50L)),
    init_points = 6L, n_iter = 10L,
    acq = "ucb", kappa = 2.576, verbose = FALSE),
  error = function(e) {
    cat(sprintf("  RF Bayes failed: %s — using defaults\n", e$message))
    list(Best_Par   = c(ntree = 300, mtry = max(2L, floor(sqrt(p_tt))),
                        nodesize = 5, maxnodes = 25),
         Best_Value = NA_real_)
  })

tt_best_rf <- tt_rf_bayes$Best_Par
cat(sprintf("  RF best: ntree=%d mtry=%d nodesize=%d maxnodes=%d  CV-AUC=%.3f\n",
            round(tt_best_rf["ntree"]),
            round(tt_best_rf["mtry"]),
            round(tt_best_rf["nodesize"]),
            round(tt_best_rf["maxnodes"]),
            if (!is.na(tt_rf_bayes$Best_Value))
              round(tt_rf_bayes$Best_Value, 3) else NA))

# ── XGBoost ───────────────────────────────────────────────────────────────────
cat("\n  Optimising XGBoost...\n")

.tt_xgb_cv <- function(max_depth, eta, subsample,
                       colsample_bytree, min_child_weight, gamma) {
  max_depth        <- max(2L,    min(15L,  round(max_depth)))
  eta              <- max(0.01,  min(0.3,  eta))
  subsample        <- max(0.5,   min(1.0,  subsample))
  colsample_bytree <- max(0.5,   min(1.0,  colsample_bytree))
  min_child_weight <- max(1L,    min(20L,  round(min_child_weight)))
  gamma            <- max(0,     min(5,    gamma))
  aucs             <- numeric(N_CV_FOLDS)
  for (f in seq_len(N_CV_FOLDS)) {
    tr <- which(tt_folds != f)
    te <- tt_cv_folds[[f]]
    if (length(tr) < 10L || length(te) < 5L) { aucs[f] <- 0.5; next }
    tryCatch({
      dtr <- xgboost::xgb.DMatrix(data  = tt_X_train[tr, ],
                                  label = tt_yn_train[tr])
      dte <- xgboost::xgb.DMatrix(data  = tt_X_train[te, ],
                                  label = tt_yn_train[te])
      m   <- xgboost::xgb.train(
        params  = list(objective = "binary:logistic",
                       eval_metric = "auc",
                       max_depth = max_depth, eta = eta,
                       subsample = subsample,
                       colsample_bytree = colsample_bytree,
                       min_child_weight = min_child_weight,
                       gamma = gamma, nthread = 1L),
        data = dtr, nrounds = 500L,
        watchlist = list(test = dte),
        early_stopping_rounds = 20L,
        maximize = TRUE, verbose = 0L)
      pp <- predict(m, dte,
                    iteration_range = c(1L, m$best_iteration))
      ob <- tt_yn_train[te]
      if (length(unique(ob)) < 2L) { aucs[f] <- 0.5; next }
      aucs[f] <- as.numeric(
        pROC::auc(pROC::roc(ob, pp, quiet = TRUE)))
    }, error = function(e) aucs[f] <<- 0.5)
  }
  m_auc <- mean(aucs, na.rm = TRUE)
  if (!is.finite(m_auc)) m_auc <- 0.5
  list(Score = m_auc, Pred = 0)
}

set.seed(GLOBAL_SEED)
tt_xgb_bayes <- tryCatch(
  rBayesianOptimization::BayesianOptimization(
    FUN         = .tt_xgb_cv,
    bounds      = list(max_depth        = c(3L,   8L),
                       eta              = c(0.01, 0.2),
                       subsample        = c(0.6,  1.0),
                       colsample_bytree = c(0.6,  1.0),
                       min_child_weight = c(1L,   7L),
                       gamma            = c(0.0,  2.0)),
    init_points = 6L, n_iter = 10L,
    acq = "ucb", kappa = 2.576, verbose = FALSE),
  error = function(e) {
    cat(sprintf("  XGB Bayes failed: %s — using defaults\n", e$message))
    list(Best_Par   = c(max_depth = 6, eta = 0.1, subsample = 0.8,
                        colsample_bytree = 0.8, min_child_weight = 3,
                        gamma = 0.1),
         Best_Value = NA_real_)
  })

tt_best_xgb <- tt_xgb_bayes$Best_Par
cat(sprintf("  XGB best: max_depth=%d eta=%.3f subsample=%.2f  CV-AUC=%.3f\n",
            round(tt_best_xgb["max_depth"]),
            tt_best_xgb["eta"],
            tt_best_xgb["subsample"],
            if (!is.na(tt_xgb_bayes$Best_Value))
              round(tt_xgb_bayes$Best_Value, 3) else NA))

# ── BRT ───────────────────────────────────────────────────────────────────────
cat("\n  Optimising BRT...\n")

.tt_brt_cv <- function(tree_complexity, learning_rate, bag_fraction) {
  tree_complexity <- max(2L,    min(5L,   round(tree_complexity)))
  learning_rate   <- max(0.001, min(0.05, learning_rate))
  bag_fraction    <- max(0.5,   min(0.9,  bag_fraction))
  aucs            <- numeric(N_CV_FOLDS)
  for (f in seq_len(N_CV_FOLDS)) {
    tr <- which(tt_folds != f)
    te <- tt_cv_folds[[f]]
    if (length(tr) < 10L || length(te) < 5L) { aucs[f] <- 0.5; next }
    tryCatch({
      bdf    <- as.data.frame(tt_X_train[tr, ])
      bdf$pa <- tt_yn_train[tr]
      m <- gbm::gbm(
        formula           = pa ~ .,
        data              = bdf,
        distribution      = "bernoulli",
        n.trees           = 1000L,
        interaction.depth = tree_complexity,
        shrinkage         = learning_rate,
        bag.fraction      = bag_fraction,
        n.minobsinnode    = 10L,
        verbose           = FALSE)
      pp  <- predict(m,
                     newdata = as.data.frame(tt_X_train[te, ]),
                     n.trees = 1000L, type = "response")
      ob  <- tt_yn_train[te]
      if (length(unique(ob)) < 2L) { aucs[f] <- 0.5; next }
      aucs[f] <- as.numeric(
        pROC::auc(pROC::roc(ob, pp, quiet = TRUE)))
    }, error = function(e) aucs[f] <<- 0.5)
  }
  m_auc <- mean(aucs, na.rm = TRUE)
  if (!is.finite(m_auc)) m_auc <- 0.5
  list(Score = m_auc, Pred = 0)
}

set.seed(GLOBAL_SEED)
tt_brt_bayes <- tryCatch(
  rBayesianOptimization::BayesianOptimization(
    FUN         = .tt_brt_cv,
    bounds      = list(tree_complexity = c(2L,   5L),
                       learning_rate   = c(0.001, 0.05),
                       bag_fraction    = c(0.5,  0.9)),
    init_points = 5L, n_iter = 8L,
    acq = "ucb", kappa = 2.576, verbose = FALSE),
  error = function(e) {
    cat(sprintf("  BRT Bayes failed: %s — using defaults\n", e$message))
    list(Best_Par   = c(tree_complexity = 3,
                        learning_rate = 0.01,
                        bag_fraction = 0.75),
         Best_Value = NA_real_)
  })

tt_best_brt_params <- tt_brt_bayes$Best_Par
cat(sprintf("  BRT best: tc=%d lr=%.4f bf=%.2f  CV-AUC=%.3f\n",
            round(tt_best_brt_params["tree_complexity"]),
            tt_best_brt_params["learning_rate"],
            tt_best_brt_params["bag_fraction"],
            if (!is.na(tt_brt_bayes$Best_Value))
              round(tt_brt_bayes$Best_Value, 3) else NA))

# Save hyperparameters
write.csv(
  rbind(
    data.frame(model="RF",
               parameter = names(tt_best_rf),
               value     = round(as.numeric(tt_best_rf), 3)),
    data.frame(model="XGBoost",
               parameter = names(tt_best_xgb),
               value     = round(as.numeric(tt_best_xgb), 3)),
    data.frame(model="BRT",
               parameter = names(tt_best_brt_params),
               value     = round(as.numeric(tt_best_brt_params), 3))
  ),
  file.path(tt_dir, "tt_hyperparameters.csv"),
  row.names = FALSE)

cat("\n2.7i complete.\n\n")
.log("2.7i complete")


############################################
# 2.7j — FINAL MODEL TRAINING
############################################

cat("-------------------------------------------------------\n")
cat("2.7j  FINAL MODEL TRAINING ON tt_train_combined\n")
cat("-------------------------------------------------------\n\n")

set.seed(GLOBAL_SEED)

# RF
tt_final_rf <- tryCatch({
  randomForest::randomForest(
    x          = tt_X_train,
    y          = tt_y_train,
    ntree      = as.integer(round(tt_best_rf["ntree"])),
    mtry       = as.integer(round(tt_best_rf["mtry"])),
    nodesize   = as.integer(round(tt_best_rf["nodesize"])),
    maxnodes   = as.integer(round(tt_best_rf["maxnodes"])),
    importance = TRUE,
    do.trace   = FALSE)
}, error = function(e) {
  cat(sprintf("  RF training failed: %s\n", e$message)); NULL })

if (!is.null(tt_final_rf)) {
  cat(sprintf("  RF trained. OOB error: %.4f\n",
              tail(tt_final_rf$err.rate[, "OOB"], 1L)))
  saveRDS(tt_final_rf, file.path(tt_dir, "tt_final_rf.rds"))
}

# XGBoost
set.seed(GLOBAL_SEED)
tt_final_xgb <- tryCatch({
  dtrain <- xgboost::xgb.DMatrix(data  = tt_X_train,
                                 label = tt_yn_train)
  val_idx <- sample(nrow(tt_X_train), floor(nrow(tt_X_train) * 0.2))
  dval    <- xgboost::xgb.DMatrix(
    data  = tt_X_train[val_idx, ],
    label = tt_yn_train[val_idx])
  xgboost::xgb.train(
    params = list(
      objective        = "binary:logistic",
      eval_metric      = "auc",
      max_depth        = as.integer(round(tt_best_xgb["max_depth"])),
      eta              = as.numeric(tt_best_xgb["eta"]),
      subsample        = as.numeric(tt_best_xgb["subsample"]),
      colsample_bytree = as.numeric(tt_best_xgb["colsample_bytree"]),
      min_child_weight = as.integer(round(tt_best_xgb["min_child_weight"])),
      gamma            = as.numeric(tt_best_xgb["gamma"]),
      nthread          = max(1L, parallel::detectCores() - 1L)),
    data                  = dtrain,
    nrounds               = 1000L,
    watchlist             = list(val = dval),
    early_stopping_rounds = 30L,
    maximize              = TRUE,
    verbose               = 0L)
}, error = function(e) {
  cat(sprintf("  XGB training failed: %s\n", e$message)); NULL })

if (!is.null(tt_final_xgb)) {
  cat(sprintf("  XGB trained. Best iteration: %d\n",
              tt_final_xgb$best_iteration))
  saveRDS(tt_final_xgb, file.path(tt_dir, "tt_final_xgb.rds"))
}

# BRT
set.seed(GLOBAL_SEED)
brt_df_full        <- as.data.frame(tt_X_train)
brt_df_full$pa     <- tt_yn_train
brt_x_cols         <- which(names(brt_df_full) %in% TT_PREDICTOR_COLS)
brt_y_col          <- which(names(brt_df_full) == "pa")

tt_final_brt <- tryCatch(
  dismo::gbm.step(
    data            = brt_df_full,
    gbm.x           = brt_x_cols,
    gbm.y           = brt_y_col,
    family          = "bernoulli",
    tree.complexity = as.integer(round(tt_best_brt_params["tree_complexity"])),
    learning.rate   = as.numeric(tt_best_brt_params["learning_rate"]),
    bag.fraction    = as.numeric(tt_best_brt_params["bag_fraction"]),
    n.folds         = 5L,
    n.minobsinnode  = 10L,
    plot.main       = FALSE,
    verbose         = FALSE,
    silent          = TRUE),
  error = function(e) {
    cat(sprintf("  gbm.step failed: %s — fallback gbm\n", e$message))
    tryCatch({
      fb <- gbm::gbm(
        formula           = pa ~ .,
        data              = brt_df_full[, c(TT_PREDICTOR_COLS, "pa")],
        distribution      = "bernoulli",
        n.trees           = 1000L,
        interaction.depth = as.integer(round(
          tt_best_brt_params["tree_complexity"])),
        shrinkage         = as.numeric(tt_best_brt_params["learning_rate"]),
        bag.fraction      = as.numeric(tt_best_brt_params["bag_fraction"]),
        cv.folds          = 5L, verbose = FALSE)
      best_n <- gbm::gbm.perf(fb, method = "cv", plot.it = FALSE)
      fb$gbm.call <- list(best.trees = best_n)
      fb
    }, error = function(e2) {
      cat(sprintf("  BRT fallback failed: %s\n", e2$message)); NULL })
  })

if (!is.null(tt_final_brt)) {
  best_n <- tt_final_brt$gbm.call$best.trees
  cat(sprintf("  BRT trained. Best trees: %s\n",
              if (!is.null(best_n)) best_n else "unknown"))
  saveRDS(tt_final_brt, file.path(tt_dir, "tt_final_brt.rds"))
}

cat("\n2.7j complete.\n\n")
.log("2.7j complete")


############################################
# 2.7k — SOFTMAX ENSEMBLE WEIGHTS
#         (from spatial CV on training data)
############################################

cat("-------------------------------------------------------\n")
cat("2.7k  ENSEMBLE WEIGHTS (spatial CV)\n")
cat("-------------------------------------------------------\n\n")

tt_fold_aucs <- matrix(NA_real_, nrow = N_CV_FOLDS, ncol = 3L,
                       dimnames = list(NULL, c("RF","XGBoost","BRT")))

for (f in seq_len(N_CV_FOLDS)) {
  tr <- which(tt_folds != f)
  te <- tt_cv_folds[[f]]
  if (length(tr) < 10L || length(te) < 5L) next
  ob <- tt_yn_train[te]
  if (length(unique(ob)) < 2L) next
  
  # RF
  if (!is.null(tt_final_rf)) tryCatch({
    m  <- randomForest::randomForest(
      x        = tt_X_train[tr, ], y = tt_y_train[tr],
      ntree    = as.integer(round(tt_best_rf["ntree"])),
      mtry     = as.integer(round(tt_best_rf["mtry"])),
      nodesize = as.integer(round(tt_best_rf["nodesize"])),
      maxnodes = as.integer(round(tt_best_rf["maxnodes"])),
      do.trace = FALSE)
    pp <- predict(m, tt_X_train[te, ], type = "prob")[, "1"]
    tt_fold_aucs[f, "RF"] <- as.numeric(
      pROC::auc(pROC::roc(ob, pp, quiet = TRUE)))
  }, error = function(e) NULL)
  
  # XGBoost
  if (!is.null(tt_final_xgb)) tryCatch({
    dtr <- xgboost::xgb.DMatrix(data  = tt_X_train[tr, ],
                                label = tt_yn_train[tr])
    dte <- xgboost::xgb.DMatrix(data  = tt_X_train[te, ])
    m   <- xgboost::xgb.train(
      params  = list(objective = "binary:logistic", eval_metric = "auc",
                     max_depth = as.integer(round(tt_best_xgb["max_depth"])),
                     eta = as.numeric(tt_best_xgb["eta"]),
                     subsample = as.numeric(tt_best_xgb["subsample"]),
                     colsample_bytree = as.numeric(tt_best_xgb["colsample_bytree"]),
                     min_child_weight = as.integer(round(tt_best_xgb["min_child_weight"])),
                     gamma = as.numeric(tt_best_xgb["gamma"]), nthread = 1L),
      data = dtr,
      nrounds = max(50L, as.integer(tt_final_xgb$best_iteration)),
      verbose = 0L)
    pp <- predict(m, dte)
    tt_fold_aucs[f, "XGBoost"] <- as.numeric(
      pROC::auc(pROC::roc(ob, pp, quiet = TRUE)))
  }, error = function(e) NULL)
  
  # BRT
  if (!is.null(tt_final_brt)) tryCatch({
    bdf    <- as.data.frame(tt_X_train[tr, ]); bdf$pa <- tt_yn_train[tr]
    xcols  <- which(names(bdf) %in% TT_PREDICTOR_COLS)
    ycol   <- which(names(bdf) == "pa")
    m      <- dismo::gbm.step(
      data = bdf, gbm.x = xcols, gbm.y = ycol,
      family = "bernoulli",
      tree.complexity = as.integer(round(tt_best_brt_params["tree_complexity"])),
      learning.rate   = as.numeric(tt_best_brt_params["learning_rate"]),
      bag.fraction    = as.numeric(tt_best_brt_params["bag_fraction"]),
      n.folds = 3L, plot.main = FALSE, verbose = FALSE, silent = TRUE)
    if (!is.null(m)) {
      pp <- as.numeric(predict(m, newdata = as.data.frame(tt_X_train[te, ]),
                               n.trees = m$gbm.call$best.trees,
                               type = "response"))
      tt_fold_aucs[f, "BRT"] <- as.numeric(
        pROC::auc(pROC::roc(ob, pp, quiet = TRUE)))
    }
  }, error = function(e) NULL)
}

mean_cv_auc       <- colMeans(tt_fold_aucs, na.rm = TRUE)
mean_cv_auc[!is.finite(mean_cv_auc)] <- 0.5
tt_softmax_w      <- exp(mean_cv_auc) / sum(exp(mean_cv_auc))

cat("Spatial CV AUC and softmax weights:\n")
for (mn in names(tt_softmax_w))
  cat(sprintf("  %-8s  CV-AUC=%.3f  weight=%.3f\n",
              mn, round(mean_cv_auc[mn], 3),
              round(tt_softmax_w[mn], 3)))

write.csv(
  data.frame(model       = names(tt_softmax_w),
             cv_auc      = round(as.numeric(mean_cv_auc), 3),
             weight      = round(as.numeric(tt_softmax_w), 3)),
  file.path(tt_dir, "tt_ensemble_weights.csv"),
  row.names = FALSE)

cat("\n2.7k complete.\n\n")
.log("2.7k complete")


############################################
# 2.7l — TEMPORAL EVALUATION
############################################

cat("-------------------------------------------------------\n")
cat("2.7l  TEMPORAL EVALUATION ON tt_test_combined\n")
cat("-------------------------------------------------------\n\n")

tt_preds <- list()

if (!is.null(tt_final_rf)) {
  tt_preds[["RF"]] <- tryCatch(
    predict(tt_final_rf, tt_X_test, type = "prob")[, "1"],
    error = function(e) { cat(sprintf("  RF predict failed: %s\n", e$message))
      rep(NA_real_, nrow(tt_X_test)) })
  cat("  RF predictions: OK\n")
}

if (!is.null(tt_final_xgb)) {
  tt_preds[["XGBoost"]] <- tryCatch(
    predict(tt_final_xgb,
            xgboost::xgb.DMatrix(data = tt_X_test)),
    error = function(e) { cat(sprintf("  XGB predict failed: %s\n", e$message))
      rep(NA_real_, nrow(tt_X_test)) })
  cat("  XGBoost predictions: OK\n")
}

if (!is.null(tt_final_brt)) {
  tt_preds[["BRT"]] <- tryCatch(
    as.numeric(predict(tt_final_brt,
                       newdata = as.data.frame(tt_X_test),
                       n.trees = tt_final_brt$gbm.call$best.trees,
                       type    = "response")),
    error = function(e) { cat(sprintf("  BRT predict failed: %s\n", e$message))
      rep(NA_real_, nrow(tt_X_test)) })
  cat("  BRT predictions: OK\n")
}

# Ensemble
avail_mods <- names(tt_preds)[
  !sapply(tt_preds, function(p) all(is.na(p)))]

if (length(avail_mods) >= 2L) {
  pred_mat    <- do.call(cbind, tt_preds[avail_mods])
  ww          <- tt_softmax_w[avail_mods]
  ww          <- ww / sum(ww)
  tt_preds[["Ensemble"]] <- as.numeric(pred_mat %*% ww)
  cat("  Ensemble predictions: OK\n")
} else if (length(avail_mods) == 1L) {
  tt_preds[["Ensemble"]] <- tt_preds[[avail_mods]]
}

cat("\n")

# Compute metrics for all models
tt_metrics_list <- lapply(names(tt_preds), function(mn) {
  pp <- tt_preds[[mn]]
  if (all(is.na(pp)) || length(unique(tt_yn_test)) < 2L) return(NULL)
  m        <- .tt_calc_metrics(tt_yn_test, pp)
  m$Model  <- mn
  m
})
tt_metrics_list <- tt_metrics_list[!sapply(tt_metrics_list, is.null)]
tt_test_metrics <- do.call(rbind, tt_metrics_list)
tt_test_metrics <- tt_test_metrics[, c("Model","AUC","TSS","Kappa",
                                       "Sens","Spec","F1","Brier")]
rownames(tt_test_metrics) <- NULL

cat("Temporal test performance:\n")
print(tt_test_metrics, row.names = FALSE)

write.csv(tt_test_metrics,
          file.path(tt_dir, "tt_temporal_test_metrics.csv"),
          row.names = FALSE)

# ── Spatial CV vs Temporal comparison ────────────────────────────────────────
tt_cv_summary <- data.frame(
  Model      = names(mean_cv_auc),
  CV_AUC     = round(as.numeric(mean_cv_auc), 3),
  stringsAsFactors = FALSE)

tt_comp <- merge(tt_cv_summary,
                 tt_test_metrics[, c("Model","AUC")],
                 by = "Model", all = TRUE)
names(tt_comp)[names(tt_comp) == "AUC"] <- "Test_AUC"
tt_comp$AUC_Drop <- round(tt_comp$CV_AUC - tt_comp$Test_AUC, 3)

cat("\nSpatial CV vs Temporal AUC:\n")
print(tt_comp, row.names = FALSE)
write.csv(tt_comp,
          file.path(tt_dir, "tt_cv_vs_temporal_auc2_0.csv"),
          row.names = FALSE)

# ── Monthly AUC on test set ───────────────────────────────────────────────────
test_months    <- as.integer(tt_test_combined$month_num)
monthly_auc_rows <- list()

for (m_num in sort(unique(test_months))) {
  idx <- which(test_months == m_num)
  if (length(idx) < 5L) next
  ob  <- tt_yn_test[idx]
  if (length(unique(ob)) < 2L) next
  for (mn in names(tt_preds)) {
    pp <- tt_preds[[mn]][idx]
    if (all(is.na(pp))) next
    auc_v <- tryCatch(
      as.numeric(pROC::auc(pROC::roc(ob, pp, quiet = TRUE))),
      error = function(e) NA_real_)
    monthly_auc_rows[[length(monthly_auc_rows) + 1L]] <- data.frame(
      Model      = mn,
      Month_num  = m_num,
      Month_name = month.name[m_num],
      N          = length(idx),
      AUC        = round(auc_v, 3),
      stringsAsFactors = FALSE)
  }
}

if (length(monthly_auc_rows) > 0L) {
  tt_monthly_auc <- do.call(rbind, monthly_auc_rows)
  write.csv(tt_monthly_auc,
            file.path(tt_dir, "tt_monthly_auc.csv"),
            row.names = FALSE)
  cat("\nMonthly AUC saved.\n")
}

# ── AUC comparison bar chart ──────────────────────────────────────────────────
tryCatch({
  comp_long <- rbind(
    data.frame(Model      = tt_comp$Model,
               Validation = "Spatial CV",
               AUC        = tt_comp$CV_AUC,
               stringsAsFactors = FALSE),
    data.frame(Model      = tt_comp$Model,
               Validation = "Temporal Test",
               AUC        = tt_comp$Test_AUC,
               stringsAsFactors = FALSE))
  comp_long <- comp_long[!is.na(comp_long$AUC), ]
  
  p_comp <- ggplot2::ggplot(
    comp_long,
    ggplot2::aes(x = Model, y = AUC, fill = Validation)) +
    ggplot2::geom_col(position = "dodge", width = 0.6) +
    ggplot2::geom_text(
      ggplot2::aes(label = sprintf("%.3f", AUC)),
      position = ggplot2::position_dodge(0.6),
      vjust = -0.4, size = 3) +
    ggplot2::scale_fill_manual(
      values = c("Spatial CV"    = "#3498DB",
                 "Temporal Test" = "#E74C3C")) +
    ggplot2::geom_hline(yintercept = 0.7,
                        linetype = "dashed",
                        colour = "grey40") +
    ggplot2::ylim(0, 1.05) +
    ggplot2::labs(title    = "Spatial CV vs Temporal Test AUC",
                  subtitle = "Dashed line = 0.70 benchmark",
                  x = NULL, y = "AUC", fill = NULL) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      plot.title      = ggplot2::element_text(face = "bold"),
      legend.position = "bottom")
  
  ggplot2::ggsave(
    file.path(tt_dir, "tt_cv_vs_temporal_auc.png"),
    p_comp, width = 8, height = 5, dpi = 300)
  cat("AUC comparison plot saved.\n")
}, error = function(e)
  cat(sprintf("AUC comparison plot failed: %s\n", e$message)))

# ── Monthly AUC line chart ────────────────────────────────────────────────────
if (exists("tt_monthly_auc") && nrow(tt_monthly_auc) > 0L) {
  tryCatch({
    tt_monthly_auc$Model <- factor(
      tt_monthly_auc$Model,
      levels = c("Ensemble","RF","XGBoost","BRT"))
    p_mon <- ggplot2::ggplot(
      tt_monthly_auc[!is.na(tt_monthly_auc$AUC), ],
      ggplot2::aes(x = Month_num, y = AUC,
                   colour = Model, group = Model)) +
      ggplot2::geom_line(linewidth = 0.9) +
      ggplot2::geom_point(size = 2.5) +
      ggplot2::scale_x_continuous(
        breaks = 1:12,
        labels = substr(month.name, 1L, 3L)) +
      ggplot2::scale_colour_manual(
        values = c(Ensemble = "#756BB1", RF      = "#2E86C1",
                   XGBoost  = "#28B463", BRT     = "#D94801")) +
      ggplot2::geom_hline(yintercept = 0.7,
                          linetype = "dashed",
                          colour = "grey50") +
      ggplot2::ylim(0.4, 1.0) +
      ggplot2::labs(
        title    = "Monthly AUC — Temporal Test Period",
        subtitle = "Dashed line = 0.70 benchmark",
        x = "Month", y = "AUC", colour = NULL) +
      ggplot2::theme_minimal(base_size = 11) +
      ggplot2::theme(
        plot.title      = ggplot2::element_text(face = "bold"),
        legend.position = "bottom")
    
    ggplot2::ggsave(
      file.path(tt_dir, "tt_monthly_auc.png"),
      p_mon, width = 10, height = 5, dpi = 300)
    cat("Monthly AUC plot saved.\n")
  }, error = function(e)
    cat(sprintf("Monthly AUC plot failed: %s\n", e$message)))
}

cat("\n2.7l complete.\n\n")
.log("2.7l complete")


############################################
# 2.7m — SHAP ANALYSIS
# Train SHAP + Test SHAP + comparison
############################################

cat("-------------------------------------------------------\n")
cat("2.7m  SHAP ANALYSIS\n")
cat("-------------------------------------------------------\n\n")

.tt_plot_shap <- function(shap_mat, X_mat, feature_labels,
                          title_str, filepath, n_sample = 500L) {
  tryCatch({
    set.seed(GLOBAL_SEED)
    idx <- if (nrow(shap_mat) > n_sample)
      sample(nrow(shap_mat), n_sample) else seq_len(nrow(shap_mat))
    
    shap_s <- shap_mat[idx, , drop = FALSE]
    X_s    <- X_mat[idx,   , drop = FALSE]
    
    mean_abs <- sort(colMeans(abs(shap_s), na.rm = TRUE), decreasing = TRUE)
    var_order <- names(mean_abs)
    
    shap_long <- do.call(rbind, lapply(var_order, function(v) {
      data.frame(
        variable    = feature_labels[v],
        shap_value  = shap_s[, v],
        feature_val = as.numeric(
          (X_s[, v] - min(X_s[, v], na.rm = TRUE)) /
            (max(X_s[, v], na.rm = TRUE) -
               min(X_s[, v], na.rm = TRUE) + 1e-9)),
        stringsAsFactors = FALSE)
    }))
    shap_long$variable <- factor(shap_long$variable,
                                 levels = rev(feature_labels[var_order]))
    
    # Mean |SHAP| bar
    imp_df          <- data.frame(
      variable  = feature_labels[var_order],
      mean_shap = as.numeric(mean_abs),
      stringsAsFactors = FALSE)
    imp_df$variable <- factor(imp_df$variable,
                              levels = rev(feature_labels[var_order]))
    
    p_bar <- ggplot2::ggplot(
      imp_df,
      ggplot2::aes(x = mean_shap, y = variable)) +
      ggplot2::geom_col(fill = "#756BB1", width = 0.7) +
      ggplot2::labs(x = "Mean |SHAP|", y = NULL,
                    title = paste0(title_str, " — Mean |SHAP|")) +
      ggplot2::theme_minimal(base_size = 10) +
      ggplot2::theme(
        plot.title = ggplot2::element_text(face = "bold", size = 9))
    
    p_bee <- ggplot2::ggplot(
      shap_long,
      ggplot2::aes(x = shap_value, y = variable,
                   colour = feature_val)) +
      ggbeeswarm::geom_quasirandom(
        groupOnX = FALSE, size = 0.9, alpha = 0.6,
        width = 0.35) +
      ggplot2::scale_colour_gradient(
        low = "#3182BD", high = "#E74C3C",
        name = "Feature\nvalue\n(norm.)") +
      ggplot2::geom_vline(xintercept = 0, colour = "grey40",
                          linewidth = 0.4) +
      ggplot2::labs(x = "SHAP value", y = NULL,
                    title = paste0(title_str, " — SHAP Beeswarm")) +
      ggplot2::theme_minimal(base_size = 10) +
      ggplot2::theme(
        plot.title      = ggplot2::element_text(face = "bold", size = 9),
        legend.position = "right")
    
    p_combined <- patchwork::wrap_plots(p_bar, p_bee, ncol = 2L)
    
    n_vars   <- length(var_order)
    fig_h    <- max(5, n_vars * 0.45)
    
    ggplot2::ggsave(filepath, p_combined,
                    width = 14, height = fig_h, dpi = 300)
    cat(sprintf("  Saved: %s\n", filepath))
    
  }, error = function(e)
    cat(sprintf("  SHAP plot failed (%s): %s\n", title_str, e$message)))
}

# Feature labels for the TT predictor set (direct lags)
tt_feature_labels <- c(
  slope_deg                  = "Slope (deg)",
  lc_grassland               = "Grassland",
  lc_savanna                 = "Savanna",
  lc_cropland_natural_mosaic = "Cropland-Natural Mosaic",
  lc_urban                   = "Urban",
  lc_cropland                = "Cropland",
  lc_permanent_wetland       = "Permanent Wetland",
  precip_lag1                = "Rainfall Lag 1mo",
  precip_lag2                = "Rainfall Lag 2mo",
  precip_lag3                = "Rainfall Lag 3mo",
  ndvi_lag1                  = "NDVI Lag 1mo",
  ndvi_lag2                  = "NDVI Lag 2mo",
  ndvi_lag3                  = "NDVI Lag 3mo",
  mndwi_lag1                 = "MNDWI Lag 1mo",
  mndwi_lag2                 = "MNDWI Lag 2mo",
  mndwi_lag3                 = "MNDWI Lag 3mo",
  tmin_c_lag1                = "Min Temp Lag 1mo",
  tmin_c_lag2                = "Min Temp Lag 2mo",
  tmin_c_lag3                = "Min Temp Lag 3mo"
)

# XGBoost SHAP on training data
if (!is.null(tt_final_xgb)) tryCatch({
  cat("  Computing XGBoost SHAP on training data...\n")
  set.seed(GLOBAL_SEED)
  n_shap     <- min(nrow(tt_X_train), 1000L)
  shap_idx   <- sample(nrow(tt_X_train), n_shap)
  dshap_tr   <- xgboost::xgb.DMatrix(data = tt_X_train[shap_idx, ])
  shap_tr    <- predict(tt_final_xgb, dshap_tr,
                        predcontrib = TRUE, approxcontrib = FALSE)
  shap_tr    <- shap_tr[, TT_PREDICTOR_COLS, drop = FALSE]
  
  .tt_plot_shap(
    shap_mat      = shap_tr,
    X_mat         = tt_X_train[shap_idx, ],
    feature_labels = tt_feature_labels,
    title_str     = "XGBoost — Training",
    filepath      = file.path(tt_dir, "tt_shap_train.png"))
  
  # Save SHAP values
  shap_tr_df           <- as.data.frame(shap_tr)
  shap_tr_df$dataset   <- "train"
  shap_tr_df$obs_index <- shap_idx
  write.csv(shap_tr_df,
            file.path(tt_dir, "tt_shap_train_values.csv"),
            row.names = FALSE)
  
  # XGBoost SHAP on test data
  cat("  Computing XGBoost SHAP on test data...\n")
  n_shap_te  <- min(nrow(tt_X_test), 1000L)
  shap_idx_te <- sample(nrow(tt_X_test), n_shap_te)
  dshap_te   <- xgboost::xgb.DMatrix(data = tt_X_test[shap_idx_te, ])
  shap_te    <- predict(tt_final_xgb, dshap_te,
                        predcontrib = TRUE, approxcontrib = FALSE)
  shap_te    <- shap_te[, TT_PREDICTOR_COLS, drop = FALSE]
  
  .tt_plot_shap(
    shap_mat      = shap_te,
    X_mat         = tt_X_test[shap_idx_te, ],
    feature_labels = tt_feature_labels,
    title_str     = "XGBoost — Test (Temporal)",
    filepath      = file.path(tt_dir, "tt_shap_test.png"))
  
  shap_te_df           <- as.data.frame(shap_te)
  shap_te_df$dataset   <- "test"
  shap_te_df$obs_index <- shap_idx_te
  write.csv(shap_te_df,
            file.path(tt_dir, "tt_shap_test_values.csv"),
            row.names = FALSE)
  
  # Train vs test mean |SHAP| comparison
  tryCatch({
    tr_imp <- data.frame(
      variable   = tt_feature_labels[TT_PREDICTOR_COLS],
      mean_shap  = round(colMeans(abs(shap_tr), na.rm = TRUE), 3),
      dataset    = "Training",
      stringsAsFactors = FALSE)
    te_imp <- data.frame(
      variable   = tt_feature_labels[TT_PREDICTOR_COLS],
      mean_shap  = round(colMeans(abs(shap_te), na.rm = TRUE), 3),
      dataset    = "Test (Temporal)",
      stringsAsFactors = FALSE)
    shap_comp <- rbind(tr_imp, te_imp)
    
    var_order_comp <- tr_imp$variable[
      order(tr_imp$mean_shap, decreasing = TRUE)]
    shap_comp$variable <- factor(shap_comp$variable,
                                 levels = rev(var_order_comp))
    
    p_shap_comp <- ggplot2::ggplot(
      shap_comp,
      ggplot2::aes(x = mean_shap, y = variable, fill = dataset)) +
      ggplot2::geom_col(position = "dodge", width = 0.65) +
      ggplot2::scale_fill_manual(
        values = c("Training"       = "#3498DB",
                   "Test (Temporal)"= "#E74C3C")) +
      ggplot2::labs(
        title    = "Mean |SHAP| — Training vs Temporal Test",
        subtitle = "Consistent importance = stable temporal transferability",
        x = "Mean |SHAP|", y = NULL, fill = NULL) +
      ggplot2::theme_minimal(base_size = 11) +
      ggplot2::theme(
        plot.title      = ggplot2::element_text(face = "bold"),
        legend.position = "bottom")
    
    n_vars_comp <- length(var_order_comp)
    ggplot2::ggsave(
      file.path(tt_dir, "tt_shap_train_vs_test.png"),
      p_shap_comp,
      width  = 9,
      height = max(5, n_vars_comp * 0.45),
      dpi    = 300)
    cat("  Train vs Test SHAP comparison saved.\n")
    
    write.csv(shap_comp,
              file.path(tt_dir, "tt_shap_importance_comparison.csv"),
              row.names = FALSE)
  }, error = function(e)
    cat(sprintf("  SHAP comparison plot failed: %s\n", e$message)))
  
}, error = function(e)
  cat(sprintf("  XGBoost SHAP failed: %s\n", e$message)))

cat("\n2.7m complete.\n\n")
.log("2.7m complete")


############################################
# 2.7n — PDP & ICE PLOTS
############################################

cat("-------------------------------------------------------\n")
cat("2.7n  PARTIAL DEPENDENCE & ICE PLOTS\n")
cat("-------------------------------------------------------\n\n")

if (!is.null(tt_final_rf)) tryCatch({
  
  n_pdp <- min(nrow(tt_X_train), 500L)
  set.seed(GLOBAL_SEED)
  pdp_idx <- sample(nrow(tt_X_train), n_pdp)
  pdp_df  <- as.data.frame(tt_X_train[pdp_idx, ])
  
  pdp_plots <- list()
  
  for (vname in TT_PREDICTOR_COLS) {
    
    tryCatch({
      pd_obj <- pdp::partial(
        object    = tt_final_rf,
        pred.var  = vname,
        train     = pdp_df,
        prob      = TRUE,
        plot      = FALSE,
        ice       = TRUE,
        center    = FALSE,
        progress  = FALSE)
      
      # ICE lines
      p_ice <- ggplot2::ggplot() +
        ggplot2::geom_line(
          data = pd_obj[pd_obj$yhat.id != "avg", ],
          ggplot2::aes_string(x = vname, y = "yhat",
                              group = "yhat.id"),
          colour = "grey70", alpha = 0.3, linewidth = 0.3) +
        ggplot2::geom_line(
          data = pd_obj[pd_obj$yhat.id == "avg", ],
          ggplot2::aes_string(x = vname, y = "yhat"),
          colour = "#E74C3C", linewidth = 1.2) +
        ggplot2::ylim(0, 1) +
        ggplot2::labs(
          title = tt_feature_labels[vname],
          x     = tt_feature_labels[vname],
          y     = "Predicted suitability") +
        ggplot2::theme_minimal(base_size = 9) +
        ggplot2::theme(
          plot.title = ggplot2::element_text(
            face = "bold", size = 9))
      
      pdp_plots[[vname]] <- p_ice
      
    }, error = function(e)
      cat(sprintf("  PDP failed for %s: %s\n", vname, e$message)))
  }
  
  if (length(pdp_plots) > 0L) {
    n_plots  <- length(pdp_plots)
    n_cols   <- min(3L, n_plots)
    n_rows   <- ceiling(n_plots / n_cols)
    fig_h    <- max(4, n_rows * 3)
    
    p_pdp_all <- patchwork::wrap_plots(pdp_plots, ncol = n_cols)
    
    ggplot2::ggsave(
      file.path(tt_dir, "tt_pdp_ice_all.png"),
      p_pdp_all,
      width  = n_cols * 4,
      height = fig_h,
      dpi    = 300)
    cat(sprintf("  PDP/ICE grid saved (%d panels).\n", n_plots))
  }
  
}, error = function(e)
  cat(sprintf("PDP section failed: %s\n", e$message)))

cat("\n2.7n complete.\n\n")
.log("2.7n complete")


############################################
# ASSIGN TO GLOBAL ENVIRONMENT
############################################

for (obj in c(
  "tt_best_rf", "tt_best_xgb", "tt_best_brt_params",
  "tt_final_rf", "tt_final_xgb", "tt_final_brt",
  "tt_softmax_w", "tt_fold_aucs",
  "tt_X_train", "tt_X_test",
  "tt_y_train", "tt_y_test",
  "tt_yn_train", "tt_yn_test",
  "tt_folds", "tt_cv_folds",
  "tt_preds", "tt_test_metrics", "tt_comp",
  "tt_feature_labels",
  ".tt_calc_metrics")) {
  if (exists(obj))
    assign(obj, get(obj), envir = .GlobalEnv)
}

.log("Section 2.7h-n complete")

cat("=======================================================\n")
cat("SECTION 2.7h-n COMPLETE\n")
cat("=======================================================\n\n")
cat("Outputs saved to:", tt_dir, "\n\n")
cat("Files produced:\n")
for (f in list.files(tt_dir, pattern = "\\.(csv|png|rds)$")) {
  cat(sprintf("  %s\n", f))
}
cat("\n")





############################################
# COMPREHENSIVE KDE ANALYSIS  (COMPLETE)
# Phase 1: Core analysis
# Phase 2: Maps (Uganda-clipped, white style), plots, tables
#          - maps compared to COMPLETE-DATA SDM (annual_maps)
#          - performance compared to TEMPORAL TRANSFER (TT)
#
# v-update: continuous KDE maps (Map 1 raw, Map 2 normalised) render on a
#           WHITE background with black text/outline, and the hand-drawn
#           legend bar sits at the BOTTOM-RIGHT inside the map frame.
############################################

cat("===================================================\n")
cat("COMPREHENSIVE KDE ANALYSIS\n")
cat("===================================================\n\n")

# ── Clear lingering loop variables before starting ────────────────────────────
rm(list = intersect(ls(envir = .GlobalEnv),
                    c("var", "vname", "v", "vi", "i", "j", "m",
                      "thresh", "mnum", "mn")))

# ── Inline safe variance — never calls var() by name ─────────────────────────
.safe_var <- function(x) {
  x <- x[!is.na(x) & is.finite(x)]
  n <- length(x)
  if (n < 2) return(NA_real_)
  sum((x - mean(x))^2) / (n - 1)
}


# ============================================================
# PHASE 1: CORE KDE ANALYSIS
# ============================================================

# ── Step 1: Load packages ─────────────────────────────────────────────────────
cat("=== LOADING PACKAGES ===\n")

essential_packages <- c("terra", "sf", "spatstat.geom", "spatstat.explore",
                        "pROC", "dplyr", "ggplot2")
optional_packages  <- c("viridis", "RColorBrewer", "rnaturalearth",
                        "rnaturalearthdata", "scales")

loaded_optional <- character(0)

for (pkg in essential_packages) {
  tryCatch({
    if (!require(pkg, character.only = TRUE, quietly = TRUE)) {
      install.packages(pkg, dependencies = TRUE, quiet = TRUE)
      library(pkg, character.only = TRUE, quietly = TRUE)
    }
    cat(sprintf("  %s loaded\n", pkg))
  }, error = function(e) {
    stop("Cannot load essential package: ", pkg, " — ", e$message)
  })
}

for (pkg in optional_packages) {
  tryCatch({
    if (!require(pkg, character.only = TRUE, quietly = TRUE)) {
      install.packages(pkg, dependencies = TRUE, quiet = TRUE)
      library(pkg, character.only = TRUE, quietly = TRUE)
    }
    loaded_optional <- c(loaded_optional, pkg)
    cat(sprintf("  %s loaded (optional)\n", pkg))
  }, error = function(e) {
    cat(sprintf("  %s not available (optional — skipped)\n", pkg))
  })
}

rnaturalearth_available <- "rnaturalearth" %in% loaded_optional
cat("Package loading complete\n\n")


# ── Step 2: Validate inputs and create directories ────────────────────────────
cat("=== VALIDATING INPUTS AND CREATING DIRECTORIES ===\n")

if (!exists("combined_complete"))
  stop("combined_complete not found. Run SDM pipeline sections 1-1.9b first.")
if (!exists("output_dir"))
  stop("output_dir not defined.")

kde_data_clean <- combined_complete[
  complete.cases(combined_complete[, c("lon", "lat", "pa")]) &
    combined_complete$lon >= -180 & combined_complete$lon <= 180 &
    combined_complete$lat >= -90  & combined_complete$lat <= 90 &
    combined_complete$pa %in% c(0, 1), ]

presence_count <- sum(kde_data_clean$pa == 1)
if (presence_count < 20)
  stop("Insufficient presence points (", presence_count, " < 20)")
cat(sprintf("Data validated: %d records, %d presences\n",
            nrow(kde_data_clean), presence_count))

kde_base <- file.path(output_dir, "comprehensive_kde_analysis")
kde_dirs <- list(
  base        = kde_base,
  maps        = file.path(kde_base, "maps"),
  plots       = file.path(kde_base, "plots"),
  tables      = file.path(kde_base, "tables"),
  rasters     = file.path(kde_base, "rasters"),
  diagnostics = file.path(kde_base, "diagnostics")
)

for (d in kde_dirs) {
  if (!dir.exists(d)) dir.create(d, recursive = TRUE)
}
cat("Directories created\n\n")


# ── Step 3: Temporal data split ───────────────────────────────────────────────
cat("=== TEMPORAL DATA SPLIT ===\n")

temporal_split <- local({
  data <- kde_data_clean
  data$year      <- as.numeric(data$year)
  data$month_num <- as.numeric(data$month_num)
  
  valid <- !is.na(data$year) & !is.na(data$month_num) &
    data$year >= 2010 & data$year <= 2025 &
    data$month_num >= 1 & data$month_num <= 12
  
  if (sum(valid) >= 0.8 * nrow(data)) {
    data <- data[valid, ]
    tr_pres <- data[(data$year >= 2013 & data$year < 2023) |
                      (data$year == 2023 & data$month_num <= 6), ]
    te_pres <- data[(data$year == 2023 & data$month_num >= 7) |
                      data$year >= 2024, ]
    tr_pres <- tr_pres[tr_pres$pa == 1, ]
    te_pres <- te_pres[te_pres$pa == 1, ]
    
    if (nrow(tr_pres) >= 15 && nrow(te_pres) >= 5) {
      cat(sprintf("Temporal split: train=%d  test=%d\n",
                  nrow(tr_pres), nrow(te_pres)))
      return(list(train_presence = tr_pres,
                  test_presence  = te_pres,
                  method         = "year_month"))
    }
  }
  
  cat("Using random 70/30 split\n")
  all_pres <- data[data$pa == 1, ]
  set.seed(123)
  tr_idx <- sample(seq_len(nrow(all_pres)), floor(0.7 * nrow(all_pres)))
  list(train_presence = all_pres[tr_idx,  ],
       test_presence  = all_pres[-tr_idx, ],
       method         = "random")
})

cat(sprintf("Training presence: %d  |  Test presence: %d\n\n",
            nrow(temporal_split$train_presence),
            nrow(temporal_split$test_presence)))


# ── Step 4: Generate environmental background points ──────────────────────────
cat("=== GENERATING ENVIRONMENTAL BACKGROUND ===\n")

environmental_background <- local({
  pres   <- temporal_split$train_presence
  n_bg   <- 10000
  set.seed(123)
  
  bg <- data.frame(
    lon = runif(n_bg * 2, max(29.0, min(pres$lon) - 0.5),
                min(35.5, max(pres$lon) + 0.5)),
    lat = runif(n_bg * 2, max(-2.0, min(pres$lat) - 0.5),
                min(5.0,  max(pres$lat) + 0.5))
  )
  
  bg <- bg[seq_len(min(n_bg, nrow(bg))), ]
  cat(sprintf("Generated %d background points\n\n", nrow(bg)))
  bg
})


# ── Step 5: Bandwidth sensitivity analysis ────────────────────────────────────
cat("=== BANDWIDTH SENSITIVITY ANALYSIS ===\n")

bandwidth_analysis <- local({
  
  pres <- temporal_split$train_presence
  test <- temporal_split$test_presence
  bg   <- environmental_background
  
  uganda_window <- spatstat.geom::owin(
    xrange = c(29.5, 35.5),
    yrange = c(-1.5,  4.5)
  )
  
  kde_ppp <- tryCatch({
    obj <- spatstat.geom::ppp(x      = pres$lon,
                              y      = pres$lat,
                              window = uganda_window)
    spatstat.geom::unique.ppp(obj)
  }, error = function(e) stop("Cannot create point pattern: ", e$message))
  
  cat(sprintf("Point pattern: %d unique points\n", kde_ppp$n))
  
  ref_bw <- tryCatch({
    bw_scott <- spatstat.explore::bw.scott(kde_ppp)
    mean(bw_scott)
  }, error = function(e) {
    cat("Scott bandwidth failed — using fallback\n")
    0.6
  })
  cat(sprintf("Reference bandwidth: %.4f\n", ref_bw))
  
  bw_mults <- c(0.5, 0.7, 0.85, 1.0, 1.15, 1.3, 1.5, 2.0)
  bw_seq   <- ref_bw * bw_mults
  
  results <- data.frame(
    bandwidth  = bw_seq,
    multiplier = bw_mults,
    auc        = NA_real_,
    tss        = NA_real_,
    sensitivity = NA_real_,
    specificity = NA_real_,
    success    = FALSE
  )
  
  test_sf <- st_as_sf(test, coords = c("lon", "lat"), crs = 4326)
  bg_samp <- bg[sample(seq_len(nrow(bg)), min(500, nrow(bg))), ]
  bg_sf   <- st_as_sf(bg_samp, coords = c("lon", "lat"), crs = 4326)
  
  for (bi in seq_along(bw_seq)) {
    local({
      bw <- bw_seq[bi]
      cat(sprintf("  Testing bandwidth %d/%d: %.4f\n",
                  bi, length(bw_seq), bw))
      tryCatch({
        kde_d <- spatstat.explore::density.ppp(kde_ppp,
                                               sigma = c(bw, bw),
                                               eps   = 0.01)
        kde_r <- terra::rast(kde_d)
        terra::crs(kde_r) <- "EPSG:4326"
        
        tv  <- terra::extract(kde_r, test_sf)[, 2]
        bv  <- terra::extract(kde_r, bg_sf)[, 2]
        tv  <- tv[!is.na(tv) & is.finite(tv)]
        bv  <- bv[!is.na(bv) & is.finite(bv)]
        
        if (length(tv) >= 3 && length(bv) >= 10 &&
            length(unique(c(tv, bv))) > 1) {
          obs_v  <- c(rep(1, length(tv)), rep(0, length(bv)))
          pred_v <- c(tv, bv)
          roc_v  <- pROC::roc(obs_v, pred_v,
                              levels = c(0, 1), direction = "<",
                              quiet  = TRUE)
          auc_v  <- as.numeric(pROC::auc(roc_v))
          
          if (is.finite(auc_v)) {
            best_tss  <- -Inf
            best_sens <- NA
            best_spec <- NA
            for (thr in seq(min(pred_v), max(pred_v), length.out = 100)) {
              pb <- as.numeric(pred_v > thr)
              tp <- sum(obs_v == 1 & pb == 1)
              tn <- sum(obs_v == 0 & pb == 0)
              fp <- sum(obs_v == 0 & pb == 1)
              fn <- sum(obs_v == 1 & pb == 0)
              s  <- if (tp + fn > 0) tp / (tp + fn) else 0
              sp <- if (tn + fp > 0) tn / (tn + fp) else 0
              ts <- s + sp - 1
              if (ts > best_tss) {
                best_tss  <- ts
                best_sens <- s
                best_spec <- sp
              }
            }
            results[bi, "auc"]         <<- auc_v
            results[bi, "tss"]         <<- best_tss
            results[bi, "sensitivity"] <<- best_sens
            results[bi, "specificity"] <<- best_spec
            results[bi, "success"]     <<- TRUE
            cat(sprintf("    AUC=%.3f  TSS=%.3f\n", auc_v, best_tss))
          }
        }
      }, error = function(e) cat("    Error:", e$message, "\n"))
    })
  }
  
  ok <- results[results$success, ]
  if (nrow(ok) > 0) {
    opt_idx <- which.max(ok$auc)
    opt_bw  <- ok$bandwidth[opt_idx]
    cat(sprintf("Optimal bandwidth: %.4f (AUC=%.3f)\n\n",
                opt_bw, ok$auc[opt_idx]))
  } else {
    opt_bw <- ref_bw
    cat("No successful tests — using reference bandwidth\n\n")
  }
  
  list(optimal_bandwidth    = opt_bw,
       results              = results,
       kde_ppp              = kde_ppp,
       uganda_window        = uganda_window,
       success              = nrow(ok) > 0)
})


# ── Step 6: Create main KDE model ─────────────────────────────────────────────
cat("=== CREATING MAIN KDE MODEL ===\n")

main_kde_model <- local({
  bw    <- c(bandwidth_analysis$optimal_bandwidth,
             bandwidth_analysis$optimal_bandwidth)
  kde_d <- spatstat.explore::density.ppp(bandwidth_analysis$kde_ppp,
                                         sigma = bw,
                                         eps   = 0.01)
  kde_r <- terra::rast(kde_d)
  terra::crs(kde_r) <- "EPSG:4326"
  
  rv <- terra::values(kde_r)
  rv[!is.finite(rv)] <- NA
  terra::values(kde_r) <- rv
  
  valid_v <- rv[!is.na(rv)]
  mn_v    <- min(valid_v); mx_v <- max(valid_v)
  kde_norm <- kde_r
  if (mx_v > mn_v) {
    terra::values(kde_norm) <- (rv - mn_v) / (mx_v - mn_v)
  }
  names(kde_r)    <- "kde_density"
  names(kde_norm) <- "kde_normalized"
  
  cat(sprintf("KDE created: %d x %d pixels\n\n",
              terra::nrow(kde_r), terra::ncol(kde_r)))
  
  list(raster            = kde_r,
       raster_normalized = kde_norm,
       bandwidth         = bw)
})


# ── Step 7: Temporal validation ───────────────────────────────────────────────
cat("=== TEMPORAL VALIDATION ===\n")

temporal_validation <- local({
  test <- temporal_split$test_presence
  bg   <- environmental_background
  
  if (nrow(test) == 0) {
    cat("No temporal test data\n\n")
    return(list(success = FALSE))
  }
  
  test_sf <- st_as_sf(test, coords = c("lon", "lat"), crs = 4326)
  bg_samp <- bg[sample(seq_len(nrow(bg)), min(1000, nrow(bg))), ]
  bg_sf   <- st_as_sf(bg_samp, coords = c("lon", "lat"), crs = 4326)
  
  tv <- terra::extract(main_kde_model$raster, test_sf)[, 2]
  bv <- terra::extract(main_kde_model$raster, bg_sf)[, 2]
  tv <- tv[!is.na(tv) & is.finite(tv)]
  bv <- bv[!is.na(bv) & is.finite(bv)]
  
  if (length(tv) < 3 || length(bv) < 10) {
    cat("Insufficient valid extractions\n\n")
    return(list(success = FALSE))
  }
  
  obs_v  <- c(rep(1, length(tv)), rep(0, length(bv)))
  pred_v <- c(tv, bv)
  roc_v  <- pROC::roc(obs_v, pred_v,
                      levels = c(0, 1), direction = "<", quiet = TRUE)
  auc_v  <- as.numeric(pROC::auc(roc_v))
  
  best_tss  <- -Inf; best_th <- NA
  best_sens <- NA;   best_spec <- NA
  best_acc  <- NA;   best_prec <- NA
  best_f1   <- NA
  
  for (thr in seq(min(pred_v), max(pred_v), length.out = 200)) {
    pb   <- as.numeric(pred_v > thr)
    tp   <- sum(obs_v == 1 & pb == 1)
    tn   <- sum(obs_v == 0 & pb == 0)
    fp   <- sum(obs_v == 0 & pb == 1)
    fn   <- sum(obs_v == 1 & pb == 0)
    s    <- if (tp + fn > 0) tp / (tp + fn) else 0
    sp   <- if (tn + fp > 0) tn / (tn + fp) else 0
    ts   <- s + sp - 1
    acc  <- (tp + tn) / length(obs_v)
    prec <- if (tp + fp > 0) tp / (tp + fp) else 0
    f1   <- if (prec + s > 0) 2 * prec * s / (prec + s) else 0
    if (ts > best_tss) {
      best_tss <- ts; best_th  <- thr
      best_sens <- s; best_spec <- sp
      best_acc  <- acc; best_prec <- prec; best_f1 <- f1
    }
  }
  
  cat(sprintf("AUC=%.3f  TSS=%.3f  Sensitivity=%.3f  Specificity=%.3f\n\n",
              auc_v, best_tss, best_sens, best_spec))
  
  list(auc              = auc_v,
       tss              = best_tss,
       sensitivity      = best_sens,
       specificity      = best_spec,
       accuracy         = best_acc,
       precision        = best_prec,
       f1_score         = best_f1,
       optimal_threshold = best_th,
       test_values      = tv,
       bg_values        = bv,
       roc_object       = roc_v,
       observed         = obs_v,
       predicted        = pred_v,
       success          = TRUE)
})


# ── Step 8: Save Phase 1 results ──────────────────────────────────────────────
cat("=== SAVING PHASE 1 RESULTS ===\n")
tryCatch({
  terra::writeRaster(main_kde_model$raster,
                     file.path(kde_dirs$rasters, "kde_density_raw.tif"),
                     overwrite = TRUE)
  terra::writeRaster(main_kde_model$raster_normalized,
                     file.path(kde_dirs$rasters, "kde_density_normalized.tif"),
                     overwrite = TRUE)
  cat("KDE rasters saved\n")
}, error = function(e) cat("Raster save failed:", e$message, "\n"))

tryCatch({
  write.csv(bandwidth_analysis$results,
            file.path(kde_dirs$tables, "bandwidth_sensitivity_results.csv"),
            row.names = FALSE)
}, error = function(e) NULL)

tryCatch({
  saveRDS(list(bandwidth_analysis    = bandwidth_analysis,
               main_kde_model        = main_kde_model,
               temporal_validation   = temporal_validation,
               temporal_split        = temporal_split,
               environmental_background = environmental_background,
               kde_dirs              = kde_dirs,
               timestamp             = Sys.time()),
          file.path(kde_dirs$diagnostics, "phase1_results.rds"))
  cat("Phase 1 RDS saved\n\n")
}, error = function(e) cat("Phase 1 RDS save failed:", e$message, "\n"))


# ============================================================
# PHASE 2: MAPS, PLOTS, TABLES, COMPARISON
# ============================================================

cat("===================================================\n")
cat("KDE PHASE 2 — MAPS, PLOTS, TABLES\n")
cat("===================================================\n\n")

# ── Load Uganda boundaries ────────────────────────────────────────────────────
uganda_boundaries <- local({
  ug <- NULL
  if (requireNamespace("rnaturalearth", quietly = TRUE)) {
    ug <- tryCatch(
      rnaturalearth::ne_countries(scale       = "medium",
                                  country     = "Uganda",
                                  returnclass = "sf"),
      error = function(e) NULL)
  }
  if (!is.null(ug)) {
    cat("Uganda boundaries from rnaturalearth\n")
    ug
  } else {
    cat("Using approximate Uganda boundary polygon\n")
    coords <- matrix(c(
      29.5, -1.5,  35.5, -1.5,
      35.5,  4.5,  29.5,  4.5,
      29.5, -1.5), ncol = 2, byrow = TRUE)
    sf::st_sf(name = "Uganda",
              geometry = sf::st_sfc(sf::st_polygon(list(coords)), crs = 4326))
  }
})

coord_limits <- list(xlim = c(29.3, 35.7), ylim = c(-1.7, 4.7))

# ══════════════════════════════════════════════════════════════════════════════
# STYLING + CLIP SETUP  (self-contained)
# ══════════════════════════════════════════════════════════════════════════════
UGANDA_SHP <- ""
WATER_SHP  <- "C:/personal/personal/QGIS/shapefiles uganda waterbodies/Ug_Waterbodies/Ug_Waterbodies.shp"

kde_uga_vect <- NULL
if (nzchar(UGANDA_SHP) && file.exists(UGANDA_SHP)) {
  kde_uga_vect <- tryCatch(terra::aggregate(terra::vect(UGANDA_SHP)),
                           error = function(e) NULL)
  if (!is.null(kde_uga_vect)) cat("  Uganda clip: shapefile (exact)\n")
}
if (is.null(kde_uga_vect)) {
  kde_uga_vect <- tryCatch(terra::vect(uganda_boundaries),
                           error = function(e) NULL)
  if (!is.null(kde_uga_vect))
    cat("  Uganda clip: rnaturalearth polygon (approximate)\n")
  else
    cat("  [WARN] no Uganda polygon — maps will NOT clip to Uganda\n")
}

kde_water_vect <- tryCatch(terra::vect(WATER_SHP), error = function(e) NULL)
if (is.null(kde_water_vect))
  cat("  [WARN] water shapefile not loaded — lakes will NOT be masked\n") else
    cat(sprintf("  Water mask loaded: %d features\n", nrow(kde_water_vect)))

# Clip EXACTLY to Uganda (outside → NA) and remove lakes (water → NA)
.kde_mask <- function(r) {
  if (is.null(r)) return(r)
  rr <- r
  if (!is.null(kde_uga_vect)) {
    uv <- tryCatch(
      if (!terra::same.crs(kde_uga_vect, rr))
        terra::project(kde_uga_vect, terra::crs(rr)) else kde_uga_vect,
      error = function(e) NULL)
    if (!is.null(uv)) rr <- tryCatch(terra::mask(rr, uv), error = function(e) rr)
  }
  if (!is.null(kde_water_vect)) {
    wv <- tryCatch(
      if (!terra::same.crs(kde_water_vect, rr))
        terra::project(kde_water_vect, terra::crs(rr)) else kde_water_vect,
      error = function(e) NULL)
    if (!is.null(wv))
      rr <- tryCatch(terra::mask(rr, wv, inverse = TRUE), error = function(e) rr)
  }
  rr
}

risk_pal <- colorRampPalette(
  c("#FFFFD4","#FED98E","#FE9929","#D95F0E","#993404"))(100)
MAP_CEX_MAIN <- 1.3
LEG_TICK_CEX <- 0.85
LEG_LAB_CEX  <- 1.00

tier_cols <- c("Very Low"  = "#FFFFD4",
               "Low"       = "#FED98E",
               "Moderate"  = "#FE9929",
               "High"      = "#D95F0E",
               "Very High" = "#993404")

# Hand-drawn vertical legend bar — BOTTOM-RIGHT inside the map, black text
.kde_draw_legend_bar <- function(pal, zlim = c(0,1), label = "Index",
                                 n_ticks = 5, ref_rast,
                                 tick_cex = LEG_TICK_CEX,
                                 lab_cex  = LEG_LAB_CEX) {
  e     <- as.vector(terra::ext(ref_rast))
  x_rng <- e[2] - e[1]; y_rng <- e[4] - e[3]
  # Position: bottom-right, inside the map frame, bar ~30% of map height
  lx    <- e[2] - x_rng * 0.06                              # tight to right border
  ly    <- seq(e[3] + y_rng * 0.02,                         # tight to bottom border
               e[3] + y_rng * 0.30, length.out = length(pal) + 1L)
  for (i in seq_along(pal))
    graphics::rect(lx, ly[i], lx + x_rng * 0.04, ly[i+1L],
                   col = pal[i], border = NA, xpd = TRUE)
  graphics::rect(lx, ly[1L], lx + x_rng * 0.04, ly[length(pal)+1L],
                 border = "grey40", lwd = 0.6, xpd = TRUE)
  tick_v <- seq(zlim[1], zlim[2], length.out = n_ticks)
  tick_y <- seq(ly[1L], ly[length(ly)], length.out = n_ticks)   # follows the bar
  for (i in seq_len(n_ticks))
    graphics::text(lx + x_rng * 0.047, tick_y[i],
                   sprintf("%.3f", tick_v[i]),
                   cex = tick_cex, col = "black", adj = 0, xpd = TRUE)
  graphics::text(lx + x_rng * 0.022, ly[length(ly)] + y_rng * 0.03,
                 label, adj = 0.5, cex = lab_cex,
                 col = "black", xpd = TRUE, font = 2)
}

# Continuous WHITE-style panel renderer (no hillshade)
.kde_render_panel <- function(rast_layer, pal, index_label, title_text,
                              out_path, width_in = 11, height_in = 9,
                              pct_lo = 0.02, pct_hi = 0.98) {
  bg_col       <- "white"
  txt_col      <- "black"
  rast_display <- .kde_mask(rast_layer)        # clip to Uganda + drop lakes
  vals <- terra::values(rast_display, mat = FALSE)
  vals <- vals[!is.na(vals) & is.finite(vals)]
  if (length(vals) == 0L) {
    cat(sprintf("    WARNING: %s has no valid pixels.\n", index_label))
    return(invisible(NULL))
  }
  disp_lo <- as.numeric(quantile(vals, pct_lo))
  disp_hi <- as.numeric(quantile(vals, pct_hi))
  if (disp_hi <= disp_lo) { disp_lo <- min(vals); disp_hi <- max(vals) }
  
  png(out_path, width = width_in, height = height_in, units = "in", res = 300)
  # Right margin trimmed (legend now sits INSIDE the map, not to the right)
  par(mar = c(2.5, 2.5, 3.5, 2.5), bg = bg_col)
  terra::plot(rast_display, col = pal, range = c(disp_lo, disp_hi),
              na.col = bg_col, legend = FALSE, axes = FALSE, box = FALSE,
              mar = c(2.5, 2.5, 3.5, 2.5))
  if (!is.null(kde_uga_vect))
    terra::plot(kde_uga_vect, border = txt_col, lwd = 1.0, col = NA, add = TRUE)
  .kde_draw_legend_bar(pal, zlim = c(disp_lo, disp_hi),
                       label = index_label, ref_rast = rast_display)
  graphics::title(main = title_text, col.main = txt_col,
                  cex.main = MAP_CEX_MAIN, font.main = 2)
  dev.off()
  invisible(out_path)
}

# WHITE ggplot theme for the categorical / point / diverging maps (Maps 3-7)
# (name kept as .kde_theme_dark to avoid touching call sites; now white)
.kde_theme_dark <- function() {
  ggplot2::theme_minimal(base_size = 13) +
    ggplot2::theme(
      plot.title       = ggplot2::element_text(hjust = 0.5, face = "bold",
                                               size = 16, colour = "black"),
      plot.subtitle    = ggplot2::element_text(hjust = 0.5, size = 12,
                                               colour = "grey30"),
      axis.title       = ggplot2::element_text(size = 13, colour = "black"),
      axis.text        = ggplot2::element_text(size = 11, colour = "grey30"),
      legend.title     = ggplot2::element_text(size = 13, colour = "black",
                                               face = "bold"),
      legend.text      = ggplot2::element_text(size = 11, colour = "black"),
      panel.grid       = ggplot2::element_blank(),
      panel.background = ggplot2::element_rect(fill = "white", colour = NA),
      plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
      legend.background= ggplot2::element_rect(fill = "white", colour = NA),
      legend.key       = ggplot2::element_rect(fill = "white", colour = NA))
}

# ── Risk classification helper (operates on a clipped raster) ─────────────────
.make_risk_df <- function(kde_raster) {
  rv    <- terra::values(kde_raster)
  valid <- rv[!is.na(rv) & is.finite(rv)]
  qt    <- quantile(valid, probs = c(0.75, 0.90, 0.95, 0.99))
  risk  <- rep(1L, length(rv))
  risk[!is.na(rv) & rv > qt[1]] <- 2L
  risk[!is.na(rv) & rv > qt[2]] <- 3L
  risk[!is.na(rv) & rv > qt[3]] <- 4L
  risk[!is.na(rv) & rv > qt[4]] <- 5L
  risk[is.na(rv)]  <- NA
  rr <- kde_raster; terra::values(rr) <- risk; names(rr) <- "risk"
  df <- as.data.frame(rr, xy = TRUE, na.rm = TRUE)
  names(df) <- c("lon", "lat", "risk_level")
  df$risk_category <- factor(df$risk_level, levels = 1:5,
                             labels = c("Very Low","Low","Moderate",
                                        "High","Very High"))
  list(df = df, raster = rr, thresholds = qt)
}

# Light theme retained for the Plots section (histograms, ROC, etc.)
.kde_theme <- function() {
  theme_minimal(base_size = 11) +
    theme(plot.title      = element_text(hjust = 0.5, face = "bold"),
          plot.subtitle   = element_text(hjust = 0.5, size = 9),
          panel.grid      = element_blank(),
          panel.background = element_rect(fill = "white"),
          plot.background  = element_rect(fill = "white"))
}


# ── Map 1: KDE density raw (continuous, WHITE style) ──────────────────────────
tryCatch({
  .kde_render_panel(
    main_kde_model$raster, risk_pal, "Density",
    sprintf("KDE Risk Density — Raw\nBandwidth: %.4f",
            round(mean(main_kde_model$bandwidth), 4)),
    file.path(kde_dirs$maps, "01_kde_density_raw.png"))
  cat("Map 1 saved\n")
}, error = function(e) { if (dev.cur() > 1) dev.off()
  cat("Map 1 failed:", e$message, "\n") })


# ── Map 2: KDE density normalised (continuous, WHITE style) ───────────────────
tryCatch({
  .kde_render_panel(
    main_kde_model$raster_normalized, risk_pal, "Normalised\nDensity",
    "KDE Risk Density — Normalised (0-1)",
    file.path(kde_dirs$maps, "02_kde_density_normalized.png"))
  cat("Map 2 saved\n")
}, error = function(e) { if (dev.cur() > 1) dev.off()
  cat("Map 2 failed:", e$message, "\n") })


# ── Map 3: KDE hotspots 5-tier (categorical — RETAINED, clipped) ─────────────
tryCatch({
  risk_data <- .make_risk_df(.kde_mask(main_kde_model$raster))
  terra::writeRaster(risk_data$raster,
                     file.path(kde_dirs$rasters, "kde_hotspots_5tier.tif"),
                     overwrite = TRUE)
  p <- ggplot() +
    geom_raster(data = risk_data$df,
                aes(x = lon, y = lat, fill = risk_category)) +
    geom_sf(data = uganda_boundaries, fill = NA, color = "grey20", linewidth = 0.8) +
    scale_fill_manual(name = "Occurrence density", values = tier_cols) +
    coord_sf(xlim = coord_limits$xlim, ylim = coord_limits$ylim, crs = 4326) +
    labs(title    = " ",
         subtitle = " ",
         x = "Longitude", y = "Latitude") +
    .kde_theme_dark()
  ggsave(file.path(kde_dirs$maps, "03_kde_hotspots_5tier.png"),
         p, width = 10, height = 8, dpi = 300, bg = "white")
  cat("Map 3 saved\n")
}, error = function(e) cat("Map 3 failed:", e$message, "\n"))


# ── Map 4: Uncertainty (distance to nearest training point, clipped) ─────────
tryCatch({
  kde_masked <- .kde_mask(main_kde_model$raster)
  kde_coords <- as.data.frame(kde_masked, xy = TRUE, na.rm = TRUE)[, c("x", "y")]
  samp_n     <- min(2000, nrow(kde_coords))
  set.seed(42)
  samp       <- kde_coords[sample(seq_len(nrow(kde_coords)), samp_n), ]
  names(samp) <- c("lon", "lat")
  
  pres_mat <- as.matrix(temporal_split$train_presence[, c("lon", "lat")])
  min_dists <- numeric(nrow(samp))
  for (si in seq_len(nrow(samp))) {
    diffs         <- sweep(pres_mat, 2, as.numeric(samp[si, ]), "-")
    min_dists[si] <- sqrt(min(rowSums(diffs^2)))
  }
  rm(si)
  max_d            <- quantile(min_dists, 0.95, na.rm = TRUE)
  samp$uncertainty <- pmin(min_dists / max_d, 1)
  
  p <- ggplot() +
    geom_point(data = samp, aes(x = lon, y = lat, color = uncertainty),
               size = 0.8, alpha = 0.85) +
    geom_sf(data = uganda_boundaries, fill = NA, color = "grey20", linewidth = 0.8) +
    scale_color_gradientn(name = "Uncertainty", colours = risk_pal) +
    coord_sf(xlim = coord_limits$xlim, ylim = coord_limits$ylim, crs = 4326) +
    labs(title    = "KDE Prediction Uncertainty",
         subtitle = "Distance to nearest training point (normalised)",
         x = "Longitude", y = "Latitude") +
    .kde_theme_dark()
  ggsave(file.path(kde_dirs$maps, "04_kde_uncertainty.png"),
         p, width = 10, height = 8, dpi = 300, bg = "white")
  cat("Map 4 saved\n")
}, error = function(e) cat("Map 4 failed:", e$message, "\n"))


# ── Map 5: Temporal validation (clipped density + points) ────────────────────
tryCatch({
  test_pres <- temporal_split$test_presence
  if (nrow(test_pres) > 0) {
    test_sf    <- st_as_sf(test_pres, coords = c("lon", "lat"), crs = 4326)
    test_preds <- terra::extract(main_kde_model$raster, test_sf)[, 2]
    test_pres$prediction <- test_preds
    test_pres  <- test_pres[!is.na(test_pres$prediction), ]
    
    kde_df <- as.data.frame(.kde_mask(main_kde_model$raster),
                            xy = TRUE, na.rm = TRUE)
    names(kde_df) <- c("lon", "lat", "kde_density")
    
    p <- ggplot() +
      geom_raster(data = kde_df, aes(x = lon, y = lat, fill = kde_density),
                  alpha = 0.85) +
      scale_fill_gradientn(name = "KDE\nDensity", colours = risk_pal) +
      geom_sf(data = uganda_boundaries, fill = NA, color = "grey20", linewidth = 0.8) +
      geom_point(data = temporal_split$train_presence,
                 aes(x = lon, y = lat), color = "grey45",
                 size = 0.3, alpha = 0.5, shape = 16) +
      geom_point(data = test_pres,
                 aes(x = lon, y = lat, size = prediction),
                 color = "#00E5FF", alpha = 0.85, shape = 17) +
      scale_size_continuous(name = "Test\nPrediction", range = c(0.5, 2.5)) +
      coord_sf(xlim = coord_limits$xlim, ylim = coord_limits$ylim, crs = 4326) +
      labs(title = "KDE Temporal Validation",
           subtitle = paste("Test points (triangles) n=", nrow(test_pres)),
           x = "Longitude", y = "Latitude") +
      .kde_theme_dark()
    ggsave(file.path(kde_dirs$maps, "05_kde_temporal_validation.png"),
           p, width = 10, height = 8, dpi = 300, bg = "white")
    cat("Map 5 saved\n")
  }
}, error = function(e) cat("Map 5 failed:", e$message, "\n"))


# ── Maps 6 & 7: KDE vs COMPLETE-DATA SDM (categorical/diverging) ──────────────
HIGH_THRESHOLD <- 0.6

.sdm_tif_cache <- new.env(parent = emptyenv())
.find_sdm_raster <- function(label) {
  if (exists("annual_maps") && !is.null(annual_maps[[label]])) {
    key <- paste0("sdm_", label)
    cached <- tryCatch(get(key, envir = .sdm_tif_cache), error = function(e) NULL)
    if (!is.null(cached) && file.exists(cached)) return(cached)
    tmp <- file.path(kde_dirs$rasters,
                     paste0("complete_sdm_annual_", label, ".tif"))
    ok <- tryCatch({
      terra::writeRaster(annual_maps[[label]], tmp, overwrite = TRUE); TRUE
    }, error = function(e) FALSE)
    if (ok) { assign(key, tmp, envir = .sdm_tif_cache); return(tmp) }
  }
  candidates <- c(
    file.path(output_dir, "suitability_maps", "scenario_A_LC_2013", "annual",
              paste0("annual_", label, "_LC2013.tif")),
    file.path(output_dir, "suitability_maps", "scenario_B_LC_2024", "annual",
              paste0("annual_", label, "_LC2024.tif")),
    file.path(output_dir, "suitability_maps",
              paste0("suitability_Annual_", label, ".tif"))
  )
  for (cp in candidates) if (file.exists(cp)) return(cp)
  NULL
}

for (sdm_label in c("RF", "XGBoost", "BRT", "Ensemble")) {
  local({
    lbl      <- sdm_label
    sdm_path <- .find_sdm_raster(lbl)
    if (is.null(sdm_path)) {
      cat(sprintf("Maps 6-7 skipped for %s — SDM raster not found\n", lbl))
      return(invisible())
    }
    tryCatch({
      sdm_r      <- terra::rast(sdm_path)
      sdm_res    <- terra::resample(sdm_r,
                                    main_kde_model$raster_normalized,
                                    method = "bilinear")
      kde_v      <- terra::values(main_kde_model$raster_normalized)
      sdm_v      <- terra::values(sdm_res)
      valid_idx  <- !is.na(kde_v) & !is.na(sdm_v)
      
      kde_high   <- kde_v > HIGH_THRESHOLD
      sdm_high   <- sdm_v > HIGH_THRESHOLD
      agree_v    <- rep(NA_real_, length(kde_v))
      agree_v[valid_idx & !kde_high & !sdm_high] <- 0
      agree_v[valid_idx &  kde_high & !sdm_high] <- 1
      agree_v[valid_idx & !kde_high &  sdm_high] <- 2
      agree_v[valid_idx &  kde_high &  sdm_high] <- 3
      
      agree_r <- main_kde_model$raster_normalized
      terra::values(agree_r) <- agree_v
      names(agree_r)         <- "agreement"
      agree_r <- .kde_mask(agree_r)
      agree_path <- file.path(kde_dirs$rasters,
                              paste0("kde_", lbl, "_agreement.tif"))
      terra::writeRaster(agree_r, agree_path, overwrite = TRUE)
      
      agree_df <- as.data.frame(agree_r, xy = TRUE, na.rm = TRUE)
      names(agree_df) <- c("lon", "lat", "agreement")
      agree_df$category <- factor(agree_df$agreement, levels = 0:3,
                                  labels = c("Both Low", "KDE Only",
                                             "SDM Only",    "Both High"))
      agree_cols <- c("Both Low" = "grey35", "KDE Only" = "#4575B4",
                      "SDM Only"     = "#FE9929", "Both High" = "#BD0026")
      
      p6 <- ggplot() +
        geom_raster(data = agree_df,
                    aes(x = lon, y = lat, fill = category)) +
        geom_sf(data = uganda_boundaries, fill = NA, color = "grey20",
                linewidth = 0.8) +
        scale_fill_manual(name = "Agreement", values = agree_cols) +
        coord_sf(xlim = coord_limits$xlim, ylim = coord_limits$ylim,
                 crs = 4326) +
        labs(title    = paste(" "),
             subtitle = paste(" "),
             x = "Longitude", y = "Latitude") +
        .kde_theme_dark()
      ggsave(file.path(kde_dirs$maps,
                       paste0("06_kde_sdm_agreement_", lbl, ".png")),
             p6, width = 10, height = 8, dpi = 300, bg = "white")
      
      diff_v    <- kde_v - sdm_v
      diff_r    <- main_kde_model$raster_normalized
      terra::values(diff_r) <- diff_v
      diff_r    <- .kde_mask(diff_r)
      diff_df   <- as.data.frame(diff_r, xy = TRUE, na.rm = TRUE)
      names(diff_df) <- c("lon", "lat", "difference")
      max_abs   <- max(abs(diff_df$difference), na.rm = TRUE)
      
      p7 <- ggplot() +
        geom_raster(data = diff_df,
                    aes(x = lon, y = lat, fill = difference)) +
        geom_sf(data = uganda_boundaries, fill = NA, color = "grey20",
                linewidth = 0.8) +
        scale_fill_gradient2(name      = "KDE - SDM",
                             low       = "#2166ac",
                             mid       = "grey90",
                             high      = "#b2182b",
                             midpoint  = 0,
                             limits    = c(-max_abs, max_abs)) +
        coord_sf(xlim = coord_limits$xlim, ylim = coord_limits$ylim,
                 crs = 4326) +
        labs(title    = paste("KDE vs", lbl, "- Disagreement"),
             subtitle = "Red: KDE higher | Blue: SDM higher",
             x = "Longitude", y = "Latitude") +
        .kde_theme_dark()
      ggsave(file.path(kde_dirs$maps,
                       paste0("07_kde_sdm_disagreement_", lbl, ".png")),
             p7, width = 10, height = 8, dpi = 300, bg = "white")
      
      cat(sprintf("Maps 6-7 saved for %s\n", lbl))
    }, error = function(e) cat(sprintf("Maps 6-7 failed for %s: %s\n",
                                       lbl, e$message)))
  })
}

# ── Plots ─────────────────────────────────────────────────────────────────────
cat("\n=== GENERATING PLOTS ===\n")

# Plot 1: Density histogram
tryCatch({
  rv      <- terra::values(main_kde_model$raster)
  rv      <- rv[!is.na(rv) & is.finite(rv)]
  hist_df <- data.frame(density = rv)
  p <- ggplot(hist_df, aes(x = density)) +
    geom_histogram(bins = 50, fill = "skyblue", color = "black", alpha = 0.7) +
    geom_vline(xintercept = mean(rv),               color = "red",    linetype = "dashed") +
    geom_vline(xintercept = quantile(rv, 0.8),      color = "orange", linetype = "dashed") +
    labs(title = "KDE Density Distribution",
         subtitle = paste("Mean (red) =", round(mean(rv), 6)),
         x = "KDE Density", y = "Frequency") +
    .kde_theme()
  ggsave(file.path(kde_dirs$plots, "plot1_density_histogram.png"),
         p, width = 10, height = 6, dpi = 300, bg = "white")
  cat("Plot 1 saved\n")
}, error = function(e) cat("Plot 1 failed:", e$message, "\n"))

# Plot 2: Bandwidth sensitivity
tryCatch({
  bw_ok <- bandwidth_analysis$results[bandwidth_analysis$results$success, ]
  if (nrow(bw_ok) > 0) {
    p <- ggplot(bw_ok, aes(x = bandwidth)) +
      geom_line(aes(y = auc),  color = "blue",      linewidth = 1.2) +
      geom_point(aes(y = auc), color = "blue",      size = 3) +
      geom_line(aes(y = tss),  color = "darkgreen", linewidth = 1, linetype = "solid") +
      geom_vline(xintercept = bandwidth_analysis$optimal_bandwidth,
                 linetype = "dashed", color = "red") +
      labs(title    = "Bandwidth Sensitivity Analysis",
           subtitle = paste("Optimal:", round(bandwidth_analysis$optimal_bandwidth, 4),
                            "| AUC (blue), TSS (green)"),
           x = "Bandwidth (degrees)", y = "Metric Value") +
      .kde_theme()
    ggsave(file.path(kde_dirs$plots, "plot2_bandwidth_sensitivity.png"),
           p, width = 10, height = 6, dpi = 300, bg = "white")
    cat("Plot 2 saved\n")
  }
}, error = function(e) cat("Plot 2 failed:", e$message, "\n"))

# Plot 3: ROC curve
tryCatch({
  if (temporal_validation$success) {
    roc_obj <- temporal_validation$roc_object
    roc_df  <- data.frame(
      specificity = rev(roc_obj$specificities),
      sensitivity = rev(roc_obj$sensitivities))
    p <- ggplot(roc_df, aes(x = 1 - specificity, y = sensitivity)) +
      geom_line(color = "blue", linewidth = 1.5) +
      geom_abline(slope = 1, intercept = 0,
                  linetype = "dashed", color = "gray50") +
      xlim(0, 1) + ylim(0, 1) +
      labs(title    = "ROC Curve - KDE Temporal Validation",
           subtitle = paste("AUC =", round(temporal_validation$auc, 3),
                            "| TSS =", round(temporal_validation$tss, 3)),
           x = "1 - Specificity", y = "Sensitivity") +
      .kde_theme() +
      theme(aspect.ratio = 1)
    ggsave(file.path(kde_dirs$plots, "plot3_roc_curve.png"),
           p, width = 8, height = 8, dpi = 300, bg = "white")
    cat("Plot 3 saved\n")
  }
}, error = function(e) cat("Plot 3 failed:", e$message, "\n"))

# Plot 4: KDE-SDM scatter — individual + combined panel
sdm_model_cols <- c(RF       = "#2171B5",
                    XGBoost  = "#238B45",
                    BRT      = "#D94801",
                    Ensemble = "#8B0000")

kde_v_global <- terra::values(main_kde_model$raster_normalized)
scatter_stats <- list()

for (sdm_lbl in names(sdm_model_cols)) {
  local({
    lbl      <- sdm_lbl
    pt_col   <- sdm_model_cols[[lbl]]
    sdm_path <- .find_sdm_raster(lbl)
    if (is.null(sdm_path)) {
      cat(sprintf("Plot 4 skipped for %s — raster not found\n", lbl))
      return(invisible())
    }
    tryCatch({
      sdm_r   <- terra::rast(sdm_path)
      sdm_res <- terra::resample(sdm_r, main_kde_model$raster_normalized,
                                 method = "bilinear")
      sdm_v   <- terra::values(sdm_res)
      valid   <- !is.na(kde_v_global) & !is.na(sdm_v) &
        is.finite(kde_v_global) & is.finite(sdm_v)
      set.seed(42)
      samp_idx <- sample(which(valid), min(5000, sum(valid)))
      sc_df    <- data.frame(kde = kde_v_global[samp_idx],
                             sdm = sdm_v[samp_idx])
      r_val    <- cor(sc_df$kde, sc_df$sdm)
      rmse_val <- sqrt(mean((sc_df$kde - sc_df$sdm)^2))
      mae_val  <- mean(abs(sc_df$kde - sc_df$sdm))
      rho_val  <- cor(kde_v_global[valid], sdm_v[valid], method = "spearman")
      
      scatter_stats[[lbl]] <<- data.frame(
        Model        = lbl,
        Pearson_r    = round(r_val,    4),
        Spearman_rho = round(rho_val,  4),
        RMSE         = round(rmse_val, 4),
        MAE          = round(mae_val,  4),
        N_pixels     = sum(valid))
      
      p <- ggplot(sc_df, aes(x = sdm, y = kde)) +
        geom_point(alpha = 0.15, size = 0.4, color = pt_col) +
        geom_smooth(method = "lm", color = "red", linewidth = 1,
                    formula = y ~ x, se = FALSE) +
        geom_abline(slope = 1, intercept = 0,
                    linetype = "dashed", color = "gray50") +
        xlim(0, 1) + ylim(0, 1) +
        labs(title    = paste("KDE vs", lbl),
             subtitle = paste("r =", round(r_val, 3),
                              "| RMSE =", round(rmse_val, 3)),
             x = "SDM Suitability", y = "KDE Density (normalised)") +
        .kde_theme() + theme(aspect.ratio = 1)
      ggsave(file.path(kde_dirs$plots,
                       paste0("plot4_kde_sdm_scatter_", lbl, ".png")),
             p, width = 7, height = 7, dpi = 300, bg = "white")
      cat(sprintf("Plot 4 saved: KDE vs %s  r=%.3f  RMSE=%.3f\n",
                  lbl, r_val, rmse_val))
    }, error = function(e) cat(sprintf("Plot 4 failed for %s: %s\n",
                                       lbl, e$message)))
  })
}

# Combined panel scatter
tryCatch({
  panel_list <- list()
  for (lbl in names(sdm_model_cols)) {
    sdm_path <- .find_sdm_raster(lbl)
    if (is.null(sdm_path)) next
    sdm_r   <- terra::rast(sdm_path)
    sdm_res <- terra::resample(sdm_r, main_kde_model$raster_normalized,
                               method = "bilinear")
    sdm_v   <- terra::values(sdm_res)
    valid   <- !is.na(kde_v_global) & !is.na(sdm_v) &
      is.finite(kde_v_global) & is.finite(sdm_v)
    set.seed(42)
    si      <- sample(which(valid), min(3000, sum(valid)))
    r_val   <- round(cor(kde_v_global[si], sdm_v[si]), 3)
    rmse_v  <- round(sqrt(mean((kde_v_global[si] - sdm_v[si])^2)), 3)
    panel_list[[lbl]] <- data.frame(
      kde   = kde_v_global[si],
      sdm   = sdm_v[si],
      model = paste0(lbl, "\nr=", r_val, " RMSE=", rmse_v))
  }
  if (length(panel_list) > 0) {
    combined_sc <- do.call(rbind, panel_list)
    combined_sc$model <- factor(combined_sc$model,
                                levels = unique(combined_sc$model))
    p_all <- ggplot(combined_sc, aes(x = sdm, y = kde)) +
      geom_point(alpha = 0.12, size = 0.3, color = "steelblue") +
      geom_smooth(method = "lm", color = "red", linewidth = 0.8,
                  formula = y ~ x, se = FALSE) +
      geom_abline(slope = 1, intercept = 0,
                  linetype = "dashed", color = "gray50", linewidth = 0.5) +
      facet_wrap(~model, ncol = 2) +
      xlim(0, 1) + ylim(0, 1) +
      labs(title = "KDE vs Complete-data SDM Models — Spatial Correlation",
           x = "SDM Suitability (0-1)", y = "KDE Density (normalised 0-1)") +
      .kde_theme() +
      theme(aspect.ratio = 1, strip.text = element_text(face = "bold", size = 9))
    ggsave(file.path(kde_dirs$plots, "plot4_kde_sdm_scatter_all_models.png"),
           p_all, width = 12, height = 10, dpi = 300, bg = "white")
    cat("Plot 4 combined panel saved\n")
  }
}, error = function(e) cat("Plot 4 combined panel failed:", e$message, "\n"))

# Plot 5: Performance bar chart
tryCatch({
  if (temporal_validation$success) {
    perf_df <- data.frame(
      Metric = c("AUC","TSS","Sensitivity","Specificity","Accuracy"),
      Value  = c(temporal_validation$auc,
                 temporal_validation$tss,
                 temporal_validation$sensitivity,
                 temporal_validation$specificity,
                 temporal_validation$accuracy))
    perf_df <- perf_df[!is.na(perf_df$Value), ]
    p <- ggplot(perf_df, aes(x = Metric, y = Value)) +
      geom_bar(stat = "identity", fill = "steelblue", alpha = 0.75) +
      geom_text(aes(label = round(Value, 3)), vjust = -0.3, size = 3.5) +
      ylim(0, 1.1) +
      labs(title    = "KDE Performance Metrics",
           subtitle = "Temporal validation results",
           x = "Metric", y = "Value") +
      .kde_theme()
    ggsave(file.path(kde_dirs$plots, "plot5_performance_metrics.png"),
           p, width = 8, height = 6, dpi = 300, bg = "white")
    cat("Plot 5 saved\n")
  }
}, error = function(e) cat("Plot 5 failed:", e$message, "\n"))

# Plot 6: Spatial agreement pie chart — complete-data SDM models
for (lbl in names(sdm_model_cols)) {
  local({
    label      <- lbl
    agree_path <- file.path(kde_dirs$rasters,
                            paste0("kde_", label, "_agreement.tif"))
    if (!file.exists(agree_path)) return(invisible())
    tryCatch({
      agree_r  <- terra::rast(agree_path)
      agree_v  <- terra::values(agree_r)
      valid_v  <- agree_v[!is.na(agree_v)]
      n_valid  <- length(valid_v)
      at       <- table(valid_v)
      get_pct  <- function(k) {
        key <- as.character(k)
        if (key %in% names(at)) as.numeric(at[key]) / n_valid * 100 else 0
      }
      agree_df <- data.frame(
        Category   = c("Both Low","KDE Only","SDM Only","Both High"),
        Percentage = c(get_pct(0), get_pct(1), get_pct(2), get_pct(3))
      )
      agree_cols <- c("Both Low" = "#f0f0f0", "KDE Only" = "#2166ac",
                      "SDM Only"     = "#762a83", "Both High" = "#d73027")
      p <- ggplot(agree_df, aes(x = "", y = Percentage, fill = Category)) +
        geom_bar(stat = "identity", width = 1, color = "white") +
        coord_polar("y", start = 0) +
        scale_fill_manual(values = agree_cols) +
        geom_text(aes(label = ifelse(Percentage >= 2,
                                     paste0(round(Percentage, 1), "%"), "")),
                  position = position_stack(vjust = 0.5), size = 3.5) +
        labs(title    = paste(" "),
             subtitle = paste0(" "),
             fill     = "Agreement") +
        theme_void(base_size = 12) +
        theme(plot.title    = element_text(hjust = 0.5, face = "bold"),
              plot.subtitle = element_text(hjust = 0.5),
              legend.position = "bottom")
      ggsave(file.path(kde_dirs$plots,
                       paste0("plot6_agreement_kde_vs_", label, ".png")),
             p, width = 8, height = 8, dpi = 300, bg = "white")
      cat(sprintf("Plot 6 saved: KDE vs %s\n", label))
    }, error = function(e) cat(sprintf("Plot 6 failed for %s: %s\n",
                                       label, e$message)))
  })
}

# Plot 8: Agreement bar chart — all complete-data SDM models side by side
tryCatch({
  agree_long <- do.call(rbind, lapply(names(sdm_model_cols), function(lb) {
    local({
      ap <- file.path(kde_dirs$rasters, paste0("kde_", lb, "_agreement.tif"))
      if (!file.exists(ap)) return(NULL)
      tryCatch({
        av     <- terra::values(terra::rast(ap))
        valid  <- av[!is.na(av)]
        n      <- length(valid)
        at     <- table(valid)
        get_p  <- function(k) {
          key <- as.character(k)
          if (key %in% names(at)) as.numeric(at[key]) / n * 100 else 0
        }
        data.frame(
          Model      = lb,
          Category   = c("Both Low","KDE Only","SDM Only","Both High"),
          Percentage = c(get_p(0), get_p(1), get_p(2), get_p(3)))
      }, error = function(e) NULL)
    })
  }))
  
  if (!is.null(agree_long) && nrow(agree_long) > 0) {
    agree_long$Model    <- factor(agree_long$Model,
                                  levels = names(sdm_model_cols))
    agree_long$Category <- factor(agree_long$Category,
                                  levels = c("Both Low","KDE Only",
                                             "SDM Only","Both High"))
    agree_cols <- c("Both Low" = "#D0D0D0", "KDE Only" = "#2166ac",
                    "SDM Only"     = "#762a83", "Both High" = "#d73027")
    
    p8 <- ggplot(agree_long, aes(x = Model, y = Percentage, fill = Category)) +
      geom_bar(stat = "identity", position = "dodge", width = 0.7,
               color = "white", linewidth = 0.3) +
      geom_text(aes(label = ifelse(Percentage >= 1,
                                   paste0(round(Percentage, 1), "%"), "")),
                position = position_dodge(width = 0.7),
                vjust = -0.3, size = 2.8, fontface = "bold") +
      scale_fill_manual(name = "Agreement category", values = agree_cols) +
      labs(title    = " ",
           subtitle = paste(" "),
           x = "SDM Model", y = "% of valid pixels") +
      ylim(0, 100) +
      .kde_theme() +
      theme(legend.position = "bottom",
            axis.text.x = element_text(angle = 30, hjust = 1))
    ggsave(file.path(kde_dirs$plots,
                     "plot8_agreement_all_models_comparison.png"),
           p8, width = 12, height = 7, dpi = 300, bg = "white")
    cat("Plot 8 saved: agreement bar comparison all models\n")
  }
}, error = function(e) cat("Plot 8 failed:", e$message, "\n"))


# ── Tables ────────────────────────────────────────────────────────────────────
cat("\n=== GENERATING TABLES ===\n")

# Table 1: Hotspot statistics
tryCatch({
  rv    <- terra::values(main_kde_model$raster)
  valid <- rv[!is.na(rv) & is.finite(rv)]
  qt    <- quantile(valid, probs = c(0, 0.2, 0.4, 0.6, 0.8, 1))
  n_pix <- length(valid)
  hs <- data.frame(
    Risk_Level = c("Very Low","Low","Moderate","High","Very High"),
    Threshold_Min = round(qt[1:5], 8),
    Threshold_Max = round(qt[2:6], 8),
    Pixels     = rep(floor(n_pix / 5), 5),
    Percentage = rep(20.0, 5))
  write.csv(hs, file.path(kde_dirs$tables, "table1_hotspot_statistics.csv"),
            row.names = FALSE)
  cat("Table 1 saved\n")
}, error = function(e) cat("Table 1 failed:", e$message, "\n"))

# Table 2: Bandwidth sensitivity
tryCatch({
  bw_t <- bandwidth_analysis$results
  bw_t[, sapply(bw_t, is.numeric)] <-
    round(bw_t[, sapply(bw_t, is.numeric)], 6)
  write.csv(bw_t,
            file.path(kde_dirs$tables, "table2_bandwidth_sensitivity.csv"),
            row.names = FALSE)
  cat("Table 2 saved\n")
}, error = function(e) cat("Table 2 failed:", e$message, "\n"))

# Table 3: Validation metrics
tryCatch({
  if (temporal_validation$success) {
    vm <- data.frame(
      Metric = c("AUC","TSS","Sensitivity","Specificity",
                 "Accuracy","Precision","F1_Score",
                 "Optimal_Threshold"),
      Value  = round(c(temporal_validation$auc,
                       temporal_validation$tss,
                       temporal_validation$sensitivity,
                       temporal_validation$specificity,
                       temporal_validation$accuracy,
                       temporal_validation$precision,
                       temporal_validation$f1_score,
                       temporal_validation$optimal_threshold), 4))
    write.csv(vm,
              file.path(kde_dirs$tables, "table3_validation_metrics.csv"),
              row.names = FALSE)
    cat("Table 3 saved\n")
  }
}, error = function(e) cat("Table 3 failed:", e$message, "\n"))

# Table 4: Prediction statistics
tryCatch({
  rv    <- terra::values(main_kde_model$raster)
  valid <- rv[!is.na(rv) & is.finite(rv)]
  ps <- data.frame(
    Statistic = c("Min","Q1","Median","Mean","Q3","Max","SD",
                  "Variance","Range","Count"),
    Value = c(min(valid), quantile(valid, 0.25), median(valid),
              mean(valid), quantile(valid, 0.75), max(valid),
              sqrt(.safe_var(valid)),
              .safe_var(valid),
              diff(range(valid)),
              length(valid)))
  ps$Value[1:9] <- round(ps$Value[1:9], 8)
  write.csv(ps,
            file.path(kde_dirs$tables, "table4_prediction_statistics.csv"),
            row.names = FALSE)
  cat("Table 4 saved\n")
}, error = function(e) cat("Table 4 failed:", e$message, "\n"))

# Table 5: KDE-SDM spatial correlation — complete-data SDM models
tryCatch({
  cor_rows <- list()
  for (lbl in names(sdm_model_cols)) {
    local({
      lb       <- lbl
      sdm_path <- .find_sdm_raster(lb)
      if (is.null(sdm_path)) return(invisible())
      tryCatch({
        sdm_r   <- terra::rast(sdm_path)
        sdm_res <- terra::resample(sdm_r, main_kde_model$raster_normalized,
                                   method = "bilinear")
        kde_v   <- terra::values(main_kde_model$raster_normalized)
        sdm_v   <- terra::values(sdm_res)
        valid   <- !is.na(kde_v) & !is.na(sdm_v) &
          is.finite(kde_v) & is.finite(sdm_v)
        kv      <- kde_v[valid]; sv <- sdm_v[valid]
        cor_rows[[lb]] <<- data.frame(
          Model        = lb,
          Pearson_r    = round(cor(kv, sv, method = "pearson"),  4),
          Spearman_rho = round(cor(kv, sv, method = "spearman"), 4),
          RMSE         = round(sqrt(mean((kv - sv)^2)), 4),
          MAE          = round(mean(abs(kv - sv)),       4),
          N_Pixels     = sum(valid))
      }, error = function(e) cat(sprintf("Table 5 failed for %s: %s\n",
                                         lb, e$message)))
    })
  }
  if (length(cor_rows) > 0) {
    cor_df <- do.call(rbind, cor_rows)
    write.csv(cor_df,
              file.path(kde_dirs$tables, "table5_kde_sdm_correlation.csv"),
              row.names = FALSE)
    cat("Table 5 saved (all models)\n")
  }
}, error = function(e) cat("Table 5 failed:", e$message, "\n"))

# Table 6: Temporal comparison
tryCatch({
  tc <- data.frame(
    Dataset          = c("Training", "Testing"),
    Period           = c("2013-Jun 2023", "Jul 2023-Dec 2024"),
    Presence_Points  = c(nrow(temporal_split$train_presence),
                         nrow(temporal_split$test_presence)),
    Split_Method     = rep(temporal_split$method, 2))
  if (temporal_validation$success) {
    tc$AUC      <- c(NA, temporal_validation$auc)
    tc$TSS      <- c(NA, temporal_validation$tss)
    tc$Accuracy <- c(NA, temporal_validation$accuracy)
  }
  write.csv(tc,
            file.path(kde_dirs$tables, "table6_temporal_comparison.csv"),
            row.names = FALSE)
  cat("Table 6 saved\n")
}, error = function(e) cat("Table 6 failed:", e$message, "\n"))

# Table 7: Method-specific agreement areas — complete-data SDM models
tryCatch({
  agree_rows <- list()
  for (lbl in names(sdm_model_cols)) {
    local({
      lb         <- lbl
      agree_path <- file.path(kde_dirs$rasters,
                              paste0("kde_", lb, "_agreement.tif"))
      if (!file.exists(agree_path)) return(invisible())
      tryCatch({
        agree_r <- terra::rast(agree_path)
        agree_v <- terra::values(agree_r)
        valid_v <- agree_v[!is.na(agree_v)]
        n_valid <- length(valid_v)
        at      <- table(valid_v)
        get_n   <- function(k) {
          key <- as.character(k)
          if (key %in% names(at)) as.numeric(at[key]) else 0
        }
        ns <- c(get_n(0), get_n(1), get_n(2), get_n(3))
        agree_rows[[lb]] <<- data.frame(
          Model          = lb,
          Category       = c("Both Low","KDE_Only","SDM_Only","Both_High"),
          Pixels         = ns,
          Percentage     = round(ns / n_valid * 100, 2))
      }, error = function(e) cat(sprintf("Table 7 row failed for %s: %s\n",
                                         lb, e$message)))
    })
  }
  if (length(agree_rows) > 0) {
    agree_df <- do.call(rbind, agree_rows)
    write.csv(agree_df,
              file.path(kde_dirs$tables, "table7_method_areas.csv"),
              row.names = FALSE)
    cat("Table 7 saved (all models)\n")
  }
}, error = function(e) cat("Table 7 failed:", e$message, "\n"))

# ══════════════════════════════════════════════════════════════════════════════
# KDE vs TEMPORAL-TRANSFER (TT) PERFORMANCE
# ══════════════════════════════════════════════════════════════════════════════
cat("\n=== KDE vs TT temporal-transfer performance ===\n")
tryCatch({
  
  tt_m <- NULL
  if (exists("tt_test_metrics") && is.data.frame(tt_test_metrics)) {
    tt_m <- tt_test_metrics
    cat("  TT metrics: using in-session tt_test_metrics\n")
  } else {
    tt_csv <- file.path(output_dir, "temporal_transferability",
                        "tt_temporal_test_metrics.csv")
    if (file.exists(tt_csv)) {
      tt_m <- utils::read.csv(tt_csv, stringsAsFactors = FALSE)
      cat(sprintf("  TT metrics: read %s\n", tt_csv))
    }
  }
  
  if (is.null(tt_m)) {
    cat("  [SKIP] TT metrics not found — run Section 2.7 (TT) first.\n")
  } else if (!exists("temporal_validation") || !isTRUE(temporal_validation$success)) {
    cat("  [SKIP] KDE temporal_validation not available.\n")
  } else {
    
    g <- function(df, nm) if (nm %in% names(df)) df[[nm]] else NA_real_
    
    kde_row <- data.frame(
      Model = "KDE",
      AUC   = round(temporal_validation$auc,         4),
      TSS   = round(temporal_validation$tss,         4),
      Sens  = round(temporal_validation$sensitivity, 4),
      Spec  = round(temporal_validation$specificity, 4),
      stringsAsFactors = FALSE)
    
    tt_rows <- data.frame(
      Model = as.character(tt_m$Model),
      AUC   = round(as.numeric(g(tt_m, "AUC")),  4),
      TSS   = round(as.numeric(g(tt_m, "TSS")),  4),
      Sens  = round(as.numeric(g(tt_m, "Sens")), 4),
      Spec  = round(as.numeric(g(tt_m, "Spec")), 4),
      stringsAsFactors = FALSE)
    
    cmp <- rbind(kde_row, tt_rows)
    
    write.csv(cmp,
              file.path(kde_dirs$tables, "table8_kde_vs_tt_temporal.csv"),
              row.names = FALSE)
    cat("Temporal-transfer performance — KDE vs TT (Jul 2023 - Dec 2024):\n")
    print(cmp, row.names = FALSE)
    
    long <- rbind(
      data.frame(Model = cmp$Model, Metric = "AUC", Value = cmp$AUC),
      data.frame(Model = cmp$Model, Metric = "TSS", Value = cmp$TSS))
    long  <- long[!is.na(long$Value), ]
    long$Model  <- factor(long$Model,  levels = cmp$Model)
    long$Metric <- factor(long$Metric, levels = c("AUC", "TSS"))
    
    p_tt <- ggplot(long, aes(x = Model, y = Value, fill = Metric)) +
      geom_col(position = position_dodge(width = 0.7), width = 0.7,
               colour = "white", linewidth = 0.3) +
      geom_text(aes(label = sprintf("%.2f", Value)),
                position = position_dodge(width = 0.7),
                vjust = -0.3, size = 3, fontface = "bold") +
      scale_fill_manual(values = c(AUC = "#2171B5", TSS = "#D94801")) +
      ylim(0, 1.05) +
      labs(title    = "Temporal-transfer performance: KDE vs TT models",
           subtitle = "Hold-out test: Jul 2023 - Dec 2024 (train 2013 - Jun 2023)",
           x = "Model", y = "Metric value", fill = "Metric") +
      .kde_theme() +
      theme(legend.position = "bottom",
            axis.text.x = element_text(angle = 20, hjust = 1))
    
    ggsave(file.path(kde_dirs$plots, "plot7_kde_vs_tt_temporal.png"),
           p_tt, width = 10, height = 6, dpi = 300, bg = "white")
    cat("  Saved table8_kde_vs_tt_temporal.csv + plot7_kde_vs_tt_temporal.png\n")
  }
}, error = function(e) {
  if (dev.cur() > 1) dev.off()
  cat("KDE vs TT comparison failed:", e$message, "\n")
})

# ── Final cleanup ─────────────────────────────────────────────────────────────
rm(list = intersect(ls(envir = .GlobalEnv),
                    c("bi", "si", "lbl", "label", "sdm_label", "lb",
                      "kde_df", "norm_df", "risk_data", "samp",
                      "hist_df", "perf_df", "bw_ok", "sc_df",
                      "agree_df", "tc", "cr", "ma", "ps", "hs",
                      "bw_t", "vm", "kde_v_global", "scatter_stats",
                      "panel_list", "combined_sc", "p_all", "p8",
                      "agree_long", "cor_rows", "cor_df",
                      "agree_rows", "agree_df2", "roc_rows", "roc_df",
                      "test_sf", "bg_samp", "bg_sf", "roc_list",
                      "sdm_lbl", "sdm_model_cols")))

cat("\n===================================================\n")
cat("KDE ANALYSIS COMPLETE\n")
cat("===================================================\n\n")

cat("Outputs saved to:", kde_dirs$base, "\n\n")

cat("--- Maps (maps/) — Uganda-clipped, water masked ---\n")
cat("  01 KDE density raw (continuous, WHITE style, legend bottom-right)\n")
cat("  02 KDE density normalised (continuous, WHITE style, legend bottom-right)\n")
cat("  03 KDE hotspots 5-tier (categorical)\n")
cat("  04 KDE uncertainty\n")
cat("  05 KDE temporal validation\n")
cat("  06 KDE-SDM agreement  x 4 complete-data models (RF, XGBoost, BRT, Ensemble)\n")
cat("  07 KDE-SDM disagreement x 4 complete-data models\n\n")

cat("--- Plots (plots/) ---\n")
cat("  plot1  KDE density histogram\n")
cat("  plot2  bandwidth sensitivity curve\n")
cat("  plot3  KDE ROC curve (temporal validation)\n")
cat("  plot4  KDE vs complete-data SDM scatter x 4 + combined panel\n")
cat("  plot5  KDE performance bar chart\n")
cat("  plot6  agreement pie x 4 complete-data models\n")
cat("  plot7  KDE vs TT temporal-transfer performance (AUC/TSS bars)\n")
cat("  plot8  agreement bar chart — complete-data models\n\n")

cat("--- Tables (tables/) ---\n")
cat("  table1 hotspot statistics\n")
cat("  table2 bandwidth sensitivity\n")
cat("  table3 KDE validation metrics\n")
cat("  table4 KDE prediction statistics\n")
cat("  table5 KDE vs complete-data SDM spatial correlation x 4\n")
cat("  table6 temporal comparison\n")
cat("  table7 agreement area percentages x 4 complete-data models\n")
cat("  table8 KDE vs TT temporal-transfer performance comparison\n\n")

if (temporal_validation$success) {
  cat(sprintf("KDE temporal AUC=%.3f  TSS=%.3f  Accuracy=%.3f\n",
              temporal_validation$auc,
              temporal_validation$tss,
              temporal_validation$accuracy))
}
cat(sprintf("Optimal bandwidth: %.4f\n",
            bandwidth_analysis$optimal_bandwidth))
cat(sprintf("Training points: %d  |  Test points: %d\n",
            nrow(temporal_split$train_presence),
            nrow(temporal_split$test_presence)))