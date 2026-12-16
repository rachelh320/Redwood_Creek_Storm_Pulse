# ============================================================
# Phase 5: Propagate effective precipitation through network
# Redwood Creek Hydrograph Project
# ============================================================

required_packages <- c(
  "sf",
  "dplyr",
  "readr",
  "lubridate",
  "igraph",
  "units"
)

missing_packages <- required_packages[
  !vapply(
    required_packages,
    requireNamespace,
    logical(1),
    quietly = TRUE
  )
]

if (length(missing_packages) > 0) {
  install.packages(missing_packages)
}

library(sf)
library(dplyr)
library(readr)
library(lubridate)
library(igraph)
library(units)

# ------------------------------------------------------------
# 1. Define files and travel-time coefficient
# ------------------------------------------------------------

reach_file <- paste0(
  '/Users/Rachel/Documents/SDSU Work/GEOG 576/Final_Project/Redwood Creek Final Project/network/synthetic_stream_network/Output_Streams_Final_Project.gpkg'
)

if (!file.exists(reach_file)) {
  stop(
    paste(
      "GeoPackage not found at:",
      reach_file
    )
  )
}

cat("\nGeoPackage found at:\n")
print(reach_file)

effective_precipitation_file <-
  '/Users/Rachel/Documents/SDSU Work/GEOG 576/Final_Project/Redwood Creek Final Project/data/processed/event_with_effective_precipitation.csv'

alpha <- 0.00027778

# ------------------------------------------------------------
# 2. Import the GeoPackage reach layer
# ------------------------------------------------------------

layer_info <- st_layers(reach_file)

cat("\nGeoPackage layers:\n")
print(layer_info$name)

reach_layer <- layer_info$name[1]

reaches <- st_read(
  reach_file,
  layer = reach_layer,
  quiet = TRUE
)

# ------------------------------------------------------------
# 3. Validate fields and coordinate system
# ------------------------------------------------------------

required_fields <- c(
  "arcid",
  "from_node",
  "to_node",
  "gridcode",
  "length_m"
)

missing_fields <- setdiff(
  required_fields,
  names(reaches)
)

if (length(missing_fields) > 0) {
  stop(
    paste(
      "Missing required fields:",
      paste(missing_fields, collapse = ", ")
    )
  )
}

cat("\nActual reach fields:\n")
print(names(reaches))

cat("\nCoordinate reference system:\n")
print(st_crs(reaches))

if (st_is_longlat(reaches)) {
  stop(
    "The reach layer uses geographic coordinates in degrees. ",
    "A projected coordinate system is required."
  )
}

if (any(is.na(reaches$length_m))) {
  stop("Missing reach lengths were found.")
}

if (any(reaches$length_m <= 0)) {
  stop("Zero or negative reach lengths were found.")
}

cat("\nReach length summary in meters:\n")
print(summary(reaches$length_m))

# Compare geometry lengths with length_m
geometry_length_m <- units::drop_units(
  units::set_units(
    st_length(reaches),
    "m"
  )
)

length_comparison <- reaches %>%
  st_drop_geometry() %>%
  mutate(
    geometry_length_m = geometry_length_m,
    relative_difference =
      abs(length_m - geometry_length_m) /
      geometry_length_m
  )

cat("\nMedian relative difference between length_m and geometry length:\n")
print(
  median(
    length_comparison$relative_difference,
    na.rm = TRUE
  )
)

# ------------------------------------------------------------
# 4. Prepare reach attributes and travel times
# ------------------------------------------------------------

reach_attributes <- reaches %>%
  st_drop_geometry() %>%
  transmute(
    reach_id = as.character(arcid),
    from_node = as.character(from_node),
    to_node = as.character(to_node),
    strahler_order = as.numeric(gridcode),
    length_m = as.numeric(length_m),
    travel_time_hr = alpha * length_m
  )

if (anyDuplicated(reach_attributes$reach_id) > 0) {
  stop("Reach IDs are not unique.")
}

# ------------------------------------------------------------
# 5. Construct directed reach network
# ------------------------------------------------------------

reach_dependencies <- reach_attributes %>%
  select(
    upstream_reach = reach_id,
    upstream_node = to_node
  ) %>%
  inner_join(
    reach_attributes %>%
      select(
        downstream_reach = reach_id,
        downstream_node = from_node
      ),
    by = c("upstream_node" = "downstream_node")
  ) %>%
  filter(
    upstream_reach != downstream_reach
  ) %>%
  transmute(
    from = upstream_reach,
    to = downstream_reach
  ) %>%
  distinct()

reach_graph <- graph_from_data_frame(
  d = reach_dependencies,
  directed = TRUE,
  vertices = data.frame(
    name = reach_attributes$reach_id
  )
)

if (!is_dag(reach_graph)) {
  stop(
    "The directed network contains a cycle. ",
    "Check from_node and to_node."
  )
}

cat("\nNumber of reach segments:\n")
print(nrow(reach_attributes))

cat("\nNumber of connectivity links:\n")
print(nrow(reach_dependencies))

cat("\nNumber of weakly connected components:\n")
print(
  components(
    reach_graph,
    mode = "weak"
  )$no
)

# ------------------------------------------------------------
# 6. Process reaches from upstream to downstream
# ------------------------------------------------------------

upstream_reach_lookup <- split(
  reach_dependencies$from,
  reach_dependencies$to
)

remaining_reaches <- reach_attributes$reach_id
processed_reaches <- character(0)

cumulative_travel_time <- setNames(
  rep(NA_real_, nrow(reach_attributes)),
  reach_attributes$reach_id
)

while (length(remaining_reaches) > 0) {
  
  ready_to_process <- remaining_reaches[
    vapply(
      remaining_reaches,
      function(reach_id) {
        
        upstream_reaches <- upstream_reach_lookup[[reach_id]]
        
        # A headwater reach is ready immediately
        if (is.null(upstream_reaches)) {
          return(TRUE)
        }
        
        # A downstream reach is ready only after all upstream
        # reaches have been processed
        all(
          upstream_reaches %in% processed_reaches
        )
      },
      logical(1)
    )
  ]
  
  if (length(ready_to_process) == 0) {
    stop(
      paste(
        "The network could not be ordered.",
        "Possible cycle or inconsistent connectivity.",
        "Unprocessed reach:",
        remaining_reaches[1]
      )
    )
  }
  
  for (reach_id in ready_to_process) {
    
    own_travel_time <- reach_attributes$travel_time_hr[
      match(
        reach_id,
        reach_attributes$reach_id
      )
    ]
    
    upstream_reaches <- upstream_reach_lookup[[reach_id]]
    
    # Headwater reach
    if (is.null(upstream_reaches)) {
      
      cumulative_travel_time[reach_id] <-
        own_travel_time
      
    } else {
      
      upstream_times <- cumulative_travel_time[
        upstream_reaches
      ]
      
      if (any(!is.finite(upstream_times))) {
        stop(
          paste(
            "Upstream travel times are unavailable for reach:",
            reach_id
          )
        )
      }
      
      cumulative_travel_time[reach_id] <-
        max(upstream_times) +
        own_travel_time
    }
    
    processed_reaches <- c(
      processed_reaches,
      reach_id
    )
  }
  
  remaining_reaches <- setdiff(
    remaining_reaches,
    ready_to_process
  )
}

# ------------------------------------------------------------
# 7. Add cumulative travel times to reach attributes
# ------------------------------------------------------------

reach_attributes <- reach_attributes %>%
  mutate(
    cumulative_travel_time_hr =
      unname(cumulative_travel_time[reach_id])
  )

if (any(
  !is.finite(
    reach_attributes$cumulative_travel_time_hr
  )
)) {
  stop("Non-finite cumulative travel times were found.")
}

cat("\nAll reaches successfully ordered.\n")
cat(
  "Number of processed reaches:",
  length(processed_reaches),
  "\n"
)

cat("\nCumulative travel-time summary in hours:\n")
print(
  summary(
    reach_attributes$cumulative_travel_time_hr
  )
)
# ------------------------------------------------------------
# 8. Import effective precipitation
# ------------------------------------------------------------

effective_raw <- read_csv(
  effective_precipitation_file,
  col_types = cols(
    time = col_character(),
    precip_mm = col_double(),
    runoff_coefficient = col_double(),
    effective_precip_mm = col_double()
  )
)

effective_precipitation <- effective_raw %>%
  mutate(
    time = as.POSIXct(
      time,
      format = "%m/%d/%y %H:%M",
      tz = "America/Los_Angeles"
    )
  ) %>%
  select(
    time,
    effective_precip_mm
  ) %>%
  arrange(time)

if (nrow(effective_precipitation) == 0) {
  stop("The effective-precipitation table contains no rows.")
}

if (any(is.na(effective_precipitation$time))) {
  stop("Effective-precipitation times could not be parsed.")
}

if (any(is.na(effective_precipitation$effective_precip_mm))) {
  stop("Missing effective-precipitation values were found.")
}

# ------------------------------------------------------------
# 9. Create display times
# ------------------------------------------------------------

maximum_network_travel_time_hr <- max(
  reach_attributes$cumulative_travel_time_hr
)

if (!is.finite(maximum_network_travel_time_hr)) {
  stop("The maximum network travel time is not finite.")
}

display_times <- seq(
  from = min(effective_precipitation$time),
  to =
    max(effective_precipitation$time) +
    hours(
      ceiling(
        maximum_network_travel_time_hr
      )
    ),
  by = "1 hour"
)

# ------------------------------------------------------------
# 10. Propagate effective precipitation
# ------------------------------------------------------------

reach_level_table <- expand.grid(
  time = display_times,
  reach_id = reach_attributes$reach_id,
  stringsAsFactors = FALSE
) %>%
  as_tibble() %>%
  left_join(
    reach_attributes %>%
      select(
        reach_id,
        strahler_order,
        cumulative_travel_time_hr
      ),
    by = "reach_id"
  ) %>%
  mutate(
    source_time =
      time -
      seconds(cumulative_travel_time_hr * 3600),

    source_hour = floor_date(
      source_time,
      unit = "hour"
    )
  ) %>%
  left_join(
    effective_precipitation %>%
      rename(
        source_hour = time,
        pulse_value = effective_precip_mm
      ),
    by = "source_hour"
  ) %>%
  mutate(
    pulse_state = case_when(
      source_time < min(effective_precipitation$time) ~
        "not_yet_received",
      
      is.na(pulse_value) ~
        "outside_event",
      
      pulse_value > 0 ~
        "active",
      
      TRUE ~
        "no_pulse"
    )
  ) %>%
  select(
    time,
    reach_id,
    strahler_order,
    cumulative_travel_time_hr,
    source_time,
    pulse_value,
    pulse_state
  ) %>%
  arrange(time, reach_id)

# ------------------------------------------------------------
# 11. Format times and save outputs
# ------------------------------------------------------------

reach_level_table_for_csv <- reach_level_table %>%
  mutate(
    time = format(
      time,
      "%m/%d/%y %H:%M",
      tz = "America/Los_Angeles"
    ),
    source_time = format(
      source_time,
      "%m/%d/%y %H:%M",
      tz = "America/Los_Angeles"
    )
  )

write_csv(
  reach_attributes,
  "data/processed/reach_travel_time_attributes.csv",
  na = ""
)

write_csv(
  reach_level_table_for_csv,
  "data/processed/reach_level_effective_precipitation.csv",
  na = ""
)

cat("\nPhase 5 complete.\n")
cat(
  "Saved: data/reach_travel_time_attributes.csv\n"
)
cat(
  "Saved: data/reach_level_effective_precipitation.csv\n"
)

cat("\nReach-level table preview:\n")
print(head(reach_level_table_for_csv, 10))