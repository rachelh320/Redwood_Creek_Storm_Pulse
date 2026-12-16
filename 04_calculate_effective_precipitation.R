# ============================================================
# Phase 4: Calculate effective precipitation
# Redwood Creek Hydrograph Project
# ============================================================

library(readr)
library(dplyr)
library(lubridate)

# ------------------------------------------------------------
# 1. Import runoff coefficient and event table
# ------------------------------------------------------------

runoff_coefficient <- 0.578

event_file <- "data/processed/Redwood_Creek_Clean_Event_Table.csv"

event_data_raw <- read_csv(
  event_file,
  col_types = cols(
    time = col_character(),
    precip_mm = col_double(),
    discharge_m3s = col_double()
  )
)

# ------------------------------------------------------------
# Parse event times
# ------------------------------------------------------------

time_text <- trimws(event_data_raw$time)

parsed_time <- rep(
  as.POSIXct(
    NA,
    origin = "1970-01-01",
    tz = "America/Los_Angeles"
  ),
  length(time_text)
)

# Format: 12/24/22 17:00
is_mdy <- grepl(
  "^[0-9]{1,2}/[0-9]{1,2}/[0-9]{2} [0-9]{1,2}:[0-9]{2}$",
  time_text
)

parsed_time[is_mdy] <- as.POSIXct(
  time_text[is_mdy],
  format = "%m/%d/%y %H:%M",
  tz = "America/Los_Angeles"
)

# Format: 2022-12-25T02:00:00Z, if present
is_utc <- grepl(
  "Z$",
  time_text,
  ignore.case = TRUE
)

if (any(is_utc)) {
  
  utc_text <- time_text[is_utc] %>%
    sub("Z$", "", ., ignore.case = TRUE) %>%
    gsub("T", " ", ., fixed = TRUE)
  
  parsed_utc <- as.POSIXct(
    utc_text,
    format = "%Y-%m-%d %H:%M:%S",
    tz = "UTC"
  )
  
  parsed_time[is_utc] <- with_tz(
    parsed_utc,
    tzone = "America/Los_Angeles"
  )
}

event_data <- event_data_raw %>%
  mutate(time = parsed_time)

if (any(is.na(event_data$time))) {
  print(
    event_data_raw %>%
      mutate(parsed_time = parsed_time) %>%
      filter(is.na(parsed_time)) %>%
      select(time)
  )
  
  stop("Some event times could not be parsed.")
}
# ------------------------------------------------------------
# 3. Check precipitation values
# ------------------------------------------------------------

if (any(is.na(event_data$precip_mm))) {
  stop("Missing precipitation values were found.")
}

if (any(event_data$precip_mm < 0)) {
  stop("Negative precipitation values were found.")
}

# ------------------------------------------------------------
# 4. Reduce repeated discharge readings to hourly precipitation
# ------------------------------------------------------------

hourly_precipitation <- event_data %>%
  mutate(
    hour = floor_date(time, unit = "hour")
  ) %>%
  group_by(hour) %>%
  summarise(
    precip_mm = first(precip_mm),
    number_of_discharge_records = n(),
    number_of_precipitation_values = n_distinct(
      precip_mm,
      na.rm = TRUE
    ),
    .groups = "drop"
  )

if (any(
  hourly_precipitation$number_of_precipitation_values > 1
)) {
  stop(
    "At least one hour contains multiple precipitation values."
  )
}

# ------------------------------------------------------------
# 5. Calculate effective precipitation
# ------------------------------------------------------------

event_with_effective_precipitation <- hourly_precipitation %>%
  transmute(
    time = hour,
    precip_mm = precip_mm,
    runoff_coefficient = runoff_coefficient,
    effective_precip_mm = precip_mm * runoff_coefficient
  )

# ------------------------------------------------------------
# 6. Validate effective precipitation
# ------------------------------------------------------------

if (any(
  event_with_effective_precipitation$effective_precip_mm < 0
)) {
  stop("Negative effective-precipitation values were found.")
}

if (any(
  event_with_effective_precipitation$effective_precip_mm >
  event_with_effective_precipitation$precip_mm
)) {
  stop(
    "Effective precipitation exceeds precipitation ",
    "for at least one hourly timestep."
  )
}

# ------------------------------------------------------------
# 7. Calculate summary values
# ------------------------------------------------------------

total_precipitation_mm <- sum(
  event_with_effective_precipitation$precip_mm,
  na.rm = TRUE
)

total_effective_precipitation_mm <- sum(
  event_with_effective_precipitation$effective_precip_mm,
  na.rm = TRUE
)

maximum_effective_precipitation_mm <- max(
  event_with_effective_precipitation$effective_precip_mm,
  na.rm = TRUE
)

maximum_effective_precipitation_time <- event_with_effective_precipitation %>%
  filter(
    effective_precip_mm == maximum_effective_precipitation_mm
  ) %>%
  slice(1) %>%
  pull(time)

# ------------------------------------------------------------
# 8. Save result in Pacific Time
# ------------------------------------------------------------

output_table <- event_with_effective_precipitation %>%
  mutate(
    time = format(
      time,
      format = "%Y-%m-%d %H:%M:%S",
      tz = "America/Los_Angeles"
    )
  )

write_csv(
  output_table,
  "data/event_with_effective_precipitation.csv",
  na = ""
)

# ------------------------------------------------------------
# 9. Print results
# ------------------------------------------------------------

cat("\nRunoff coefficient:", runoff_coefficient, "\n")

cat(
  "All precipitation values nonnegative:",
  all(event_with_effective_precipitation$precip_mm >= 0),
  "\n"
)

cat(
  "All effective precipitation values nonnegative:",
  all(
    event_with_effective_precipitation$effective_precip_mm >= 0
  ),
  "\n"
)

cat(
  "Effective precipitation never exceeds precipitation:",
  all(
    event_with_effective_precipitation$effective_precip_mm <=
      event_with_effective_precipitation$precip_mm
  ),
  "\n"
)

cat(
  "\nTotal precipitation depth:",
  total_precipitation_mm,
  "mm\n"
)

cat(
  "Total effective-precipitation depth:",
  total_effective_precipitation_mm,
  "mm\n"
)

cat(
  "Maximum effective-precipitation value:",
  maximum_effective_precipitation_mm,
  "mm\n"
)

cat(
  "Time of maximum effective precipitation:",
  format(
    maximum_effective_precipitation_time,
    "%Y-%m-%d %H:%M:%S",
    tz = "America/Los_Angeles"
  ),
  "\n"
)

cat(
  "\nSaved file: data/event_with_effective_precipitation.csv\n"
)