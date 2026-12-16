# ============================================================
# Phase 6: Three-panel animation with test-frame mode
# Redwood Creek Hydrograph Project
# ============================================================
required_packages <- c(
  "sf",
  "dplyr",
  "readr",
  "lubridate",
  "ggplot2",
  "patchwork",
  "scales",
  "av",
  "ggspatial"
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
library(ggplot2)
library(patchwork)
library(scales)
library(av)
library(ggspatial)

# ------------------------------------------------------------
# 1. Settings
# ------------------------------------------------------------
project_root <- paste0(
  "/Users/Rachel/Documents/SDSU Work/GEOG 576/",
  "Final_Project/Redwood Creek Final Project/"
)

reach_file <- paste0(
  '/Users/Rachel/Documents/SDSU Work/GEOG 576/Final_Project/Redwood Creek Final Project/network/synthetic_stream_network/Output_Streams_Final_Project.gpkg'
)

reach_level_file <- paste0(
  '/Users/Rachel/Documents/SDSU Work/GEOG 576/Final_Project/Redwood Creek Final Project/data/processed/reach_level_effective_precipitation.csv'
)

boundary_file <- paste0(
  project_root,
  "network/watershed_boundary/",
  "Gage_and_watershed_boundary.gpkg")

event_file <- paste0(
  project_root,
  "data/processed/",
  "Redwood_Creek_Clean_Event_Table.csv"
)

event_discharge_file <- paste0(
  project_root,
  "data/processed/",
  "Redwood_Creek_Clean_Event_Table.csv"
)

frame_directory <- paste0(
  project_root,
  "outputs/animation_frames"
)

output_mp4 <- paste0(
  project_root,
  "outputs/Redwood_Creek_Three_Panel_Animation.mp4"
)
test_frame_output <- paste0(
  project_root,
  "outputs/test_frame.png"
)

# TRUE creates one test frame only.
# FALSE creates all frames and assembles the MP4.
test_mode <- FALSE

test_frame_time <- as.POSIXct(
  "2022-12-26 00:00:00",
  tz = "America/Los_Angeles"
)

animation_start <- as.POSIXct(
  "2022-12-26 00:00:00",
  tz = "America/Los_Angeles"
)

dir.create(
  frame_directory,
  recursive = TRUE,
  showWarnings = FALSE
)

dir.create(
  paste0(project_root, "outputs"),
  recursive = TRUE,
  showWarnings = FALSE
)

# ------------------------------------------------------------
# 2. Check required files
# ------------------------------------------------------------

input_files <- c(
  reach_file,
  boundary_file,
  reach_level_file,
  event_file
)

if (any(!file.exists(input_files))) {
  cat("\nMissing files:\n")
  print(input_files[!file.exists(input_files)])
  stop("One or more required files were not found.")
}

# ------------------------------------------------------------
# 3. Read stream network
# ------------------------------------------------------------

reach_layer <- st_layers(reach_file)$name[1]

reaches <- st_read(
  reach_file,
  layer = reach_layer,
  quiet = TRUE
) %>%
  mutate(
    reach_id = as.character(arcid),
    strahler_order = as.numeric(gridcode)
  )

if (st_is_longlat(reaches)) {
  stop("The stream network must use a projected CRS.")
}

# ------------------------------------------------------------
# 4. Read watershed boundary
# ------------------------------------------------------------

boundary_layer <- st_layers(boundary_file)$name[1]

watershed_boundary <- st_read(
  boundary_file,
  layer = boundary_layer,
  quiet = TRUE
) %>%
  st_transform(st_crs(reaches))

# ------------------------------------------------------------
# 5. Read reach-level pulse table
# ------------------------------------------------------------

reach_level <- read_csv(
  reach_level_file,
  col_types = cols(
    time = col_character(),
    reach_id = col_character(),
    strahler_order = col_double(),
    cumulative_travel_time_hr = col_double(),
    source_time = col_character(),
    pulse_value = col_double(),
    pulse_state = col_character()
  )
) %>%
  mutate(
    time = as.POSIXct(
      time,
      format = "%m/%d/%y %H:%M",
      tz = "America/Los_Angeles"
    )
  )

if (any(is.na(reach_level$time))) {
  stop("Reach-level times could not be parsed.")
}

frame_times <- sort(unique(reach_level$time))

if (test_mode) {
  
  if (!any(frame_times == test_frame_time)) {
    stop("The requested test-frame time was not found.")
  }
  
  frame_times_to_process <- test_frame_time
  
} else {
  
  frame_times_to_process <- frame_times
}

plot_end <- max(
  frame_times,
  na.rm = TRUE
)

# ------------------------------------------------------------
# 6. Read clean event table
# ------------------------------------------------------------

event_data <- read_csv(
  event_file,
  col_types = cols(
    time = col_character(),
    precip_mm = col_double(),
    discharge_m3s = col_double()
  )
) %>%
  mutate(
    time = as.POSIXct(
      time,
      format = "%m/%d/%y %H:%M",
      tz = "America/Los_Angeles"
    )
  ) %>%
  arrange(time)

if (any(is.na(event_data$time))) {
  stop("Clean event-table times could not be parsed.")
}

# ------------------------------------------------------------
# 7. Create hourly observed precipitation
# ------------------------------------------------------------

hourly_precipitation <- event_data %>%
  mutate(
    hour = floor_date(time, unit = "hour")
  ) %>%
  group_by(hour) %>%
  summarise(
    precip_mm = first(precip_mm),
    number_of_precipitation_values = n_distinct(
      precip_mm,
      na.rm = TRUE
    ),
    .groups = "drop"
  ) %>%
  rename(time = hour)

if (any(
  hourly_precipitation$number_of_precipitation_values > 1
)) {
  stop("More than one precipitation value was found within an hour.")
}

# ------------------------------------------------------------
# 8. Calculate peaks and lag time
# ------------------------------------------------------------

peak_discharge <- event_data %>%
  slice_max(
    discharge_m3s,
    n = 1,
    with_ties = FALSE
  )

peak_precipitation <- hourly_precipitation %>%
  slice_max(
    precip_mm,
    n = 1,
    with_ties = FALSE
  )

lag_time_hours <- as.numeric(
  difftime(
    peak_discharge$time,
    peak_precipitation$time,
    units = "hours"
  )
)

event_start <- min(
  event_data$time,
  na.rm = TRUE
)

# ------------------------------------------------------------
# 9. Create gage point
# ------------------------------------------------------------

gage_point <- st_as_sf(
  data.frame(
    longitude = -123.81533498,
    latitude = 40.90596479
  ),
  coords = c("longitude", "latitude"),
  crs = 4326
) %>%
  st_transform(st_crs(reaches))

# ------------------------------------------------------------
# 10. Map and graph settings
# ------------------------------------------------------------

order_breaks <- sort(
  unique(
    reaches$strahler_order[
      !is.na(reaches$strahler_order)
    ]
  )
)

boundary_bbox <- st_bbox(watershed_boundary)

x_padding <- 0.05 * (
  boundary_bbox["xmax"] -
    boundary_bbox["xmin"]
)

y_padding <- 0.05 * (
  boundary_bbox["ymax"] -
    boundary_bbox["ymin"]
)

map_xlim <- c(
  boundary_bbox["xmin"] - x_padding,
  boundary_bbox["xmax"] + x_padding
)

map_ylim <- c(
  boundary_bbox["ymin"] - y_padding,
  boundary_bbox["ymax"] + y_padding
)

discharge_y_max <- max(
  event_data$discharge_m3s,
  na.rm = TRUE
) * 1.1

precip_y_max <- max(
  hourly_precipitation$precip_mm,
  na.rm = TRUE
) * 1.2

# ------------------------------------------------------------
# 11. Create frames
# ------------------------------------------------------------

frame_paths <- character(
  length(frame_times_to_process)
)

for (i in seq_along(frame_times_to_process)) {
  
  current_time <- frame_times_to_process[i]
  
  current_reach_data <- reach_level %>%
    filter(time == current_time)
  
  # Only active reaches are colored blue.
  # All other reaches remain grey.
  current_pulse_reaches <- reaches %>%
    left_join(
      current_reach_data %>%
        select(
          reach_id,
          pulse_value,
          pulse_state
        ),
      by = "reach_id"
    ) %>%
    filter(
      pulse_state == "active",
      !is.na(pulse_value)
    )
  
  event_hour <- floor(
    as.numeric(
      difftime(
        current_time,
        event_start,
        units = "hours"
      )
    )
  )
  
  date_line <- paste0(
    format(
      current_time,
      "%d %B %Y, %H:%M Pacific Time"
    ),
    " | Event hour ",
    sprintf("%02d", event_hour)
  )
  
  # ----------------------------------------------------------
  # Panel 1: Network
  # ----------------------------------------------------------
  
  network_plot <- ggplot() +
    geom_sf(
      data = watershed_boundary,
      fill = "grey98",
      color = "grey45",
      linewidth = 0.7,
      show.legend = FALSE
    ) +
    geom_sf(
      data = reaches,
      aes(
        linewidth = strahler_order,
        linetype = "No active pulse"
      ),
      color = "grey82",
      alpha = 0.9,
      lineend = "butt",
      key_glyph = "path",
      show.legend = TRUE
    ) +
    geom_sf(
      data = current_pulse_reaches,
      aes(
        linewidth = strahler_order,
        color = pulse_value
      ),
      lineend = "butt",
      key_glyph = "path",
      show.legend = c(
        linewidth = FALSE,
        colour = TRUE,
        linetype = FALSE
      )
    ) +
    geom_sf(
      data = gage_point,
      aes(shape = "Gauge"),
      color = "red",
      size = 3.5,
      key_glyph = "point",
      show.legend = TRUE
    ) +
    scale_linewidth_continuous(
      name = "Strahler stream order",
      range = c(0.3, 2.4),
      breaks = order_breaks,
      guide = guide_legend(
        order = 1,
        override.aes = list(
          color = "grey45",
          fill = NA,
          shape = NA,
          size = 0,
          linetype = 1,
          lineend = "butt"
        )
      )
    ) +
    scale_color_gradientn(
      name = "Lagged effective\nprecipitation (mm)",
      colors = c(
        "#9ECAE1",
        "#6BAED6",
        "#3182BD",
        "#08519C",
        "#08306B"
      ),
      limits = c(0, 7),
      breaks = 0:7,
      labels = 0:7,
      oob = scales::squish,
      guide = guide_colorbar(
        order = 2,
        barwidth = 9,
        barheight = 0.6,
        ticks = TRUE
      )
    ) +
    scale_linetype_manual(
      name = NULL,
      values = c(
        "No active pulse" = "solid"
      ),
      guide = guide_legend(
        order = 3,
        override.aes = list(
          color = "grey82",
          linewidth = 1,
          shape = NA,
          size = 0,
          lineend = "butt"
        )
      )
    ) +
    scale_shape_manual(
      name = NULL,
      values = c(
        "Gauge" = 16
      ),
      guide = guide_legend(
        order = 4
      )
    ) +
    coord_sf(
      xlim = map_xlim,
      ylim = map_ylim,
      expand = FALSE
    ) +
    annotation_scale(
      location = "bl",
      width_hint = 0.25,
      unit_category = "metric",
      text_cex = 0.8,
      line_width = 0.8
    ) +
    annotation_north_arrow(
      location = "tr",
      which_north = "true",
      height = grid::unit(0.8, "in"),
      width = grid::unit(0.8, "in"),
      style = north_arrow_fancy_orienteering()
    ) +
    labs(
      title = "1. Modeled network pulse",
      subtitle = "Length-based effective travel-time model"
    ) +
    theme_minimal() +
    theme(
      legend.position = "bottom",
      legend.box = "horizontal",
      legend.direction = "horizontal",
      legend.box.just = "left",
      legend.box.margin = margin(
        l = 20,
        r = 5,
        t = 2,
        b = 2
      ),
      plot.margin = margin(
        l = 20,
        r = 10,
        t = 5,
        b = 5
      ),
      panel.grid = element_blank(),
      axis.title = element_blank(),
      axis.text = element_blank(),
      axis.ticks = element_blank(),
      plot.title = element_text(
        face = "bold",
        color = "#173F5F"
      ),
      plot.subtitle = element_text(
        color = "grey40"
      )
    )
  
  # ----------------------------------------------------------
  # Panel 2: Hydrograph
  # ----------------------------------------------------------
  
  hydrograph_plot <- ggplot(
    event_data,
    aes(
      x = time,
      y = discharge_m3s
    )
  ) +
    geom_line(
      color = "#173F5F",
      linewidth = 0.8
    ) +
    geom_point(
      data = peak_discharge,
      color = "#173F5F",
      size = 3
    ) +
    geom_vline(
      xintercept = as.numeric(current_time),
      color = "#B2182B",
      linewidth = 0.7
    ) +
    annotate(
      "text",
      x = peak_discharge$time,
      y = peak_discharge$discharge_m3s,
      label = paste0(
        "Peak: ",
        round(peak_discharge$discharge_m3s, 2),
        " m??/s"
      ),
      hjust = 0,
      vjust = -0.8,
      color = "#173F5F",
      size = 3
    ) +
    scale_y_continuous() +
    coord_cartesian(
      xlim = c(
        animation_start,
        plot_end
      ),
      ylim = c(
        0,
        discharge_y_max
      )
    ) +
    labs(
      title = "2. Observed discharge",
      subtitle = "USGS Stream Gauge 11481500",
      x = "Pacific Time",
      y = expression("Discharge (" * m^3/s * ")")
    ) +
    theme_minimal() +
    theme(
      plot.title = element_text(
        face = "bold",
        color = "#173F5F"
      ),
      plot.subtitle = element_text(
        color = "grey40"
      )
    )
  
  # ----------------------------------------------------------
  # Panel 3: Hourly precipitation
  # ----------------------------------------------------------
  
  precipitation_plot <- ggplot(
    hourly_precipitation,
    aes(
      x = time,
      y = precip_mm
    )
  ) +
    geom_col(
      fill = "#5DADE2",
      width = 3600 * 0.85
    ) +
    geom_point(
      data = peak_precipitation,
      color = "#173F5F",
      size = 3
    ) +
    geom_vline(
      xintercept = as.numeric(current_time),
      color = "#B2182B",
      linewidth = 0.7
    ) +
    annotate(
      "text",
      x = peak_precipitation$time,
      y = peak_precipitation$precip_mm,
      label = paste0(
        "Peak: ",
        round(peak_precipitation$precip_mm, 3),
        " mm/hr"
      ),
      hjust = 0,
      vjust = -0.8,
      color = "#173F5F",
      size = 3
    ) +
    scale_y_continuous() +
    coord_cartesian(
      xlim = c(
        animation_start,
        plot_end
      ),
      ylim = c(
        0,
        precip_y_max
      )
    ) +
    labs(
      title = "3. Observed hourly precipitation",
      subtitle = "NOAA NCEI Redwood Creek O'Kane station | USC00047342",
      x = "Pacific Time",
      y = "Precipitation (mm/hr)"
    ) +
    theme_minimal() +
    theme(
      plot.title = element_text(
        face = "bold",
        color = "#173F5F"
      ),
      plot.subtitle = element_text(
        color = "grey40"
      )
    )
  
  # ----------------------------------------------------------
  # Combine panels and annotations
  # ------------------------------------------------------------
  # Combine panels and collect legends across the full frame
  # ------------------------------------------------------------
  
  right_column <- (
    hydrograph_plot /
      precipitation_plot
  ) +
    plot_layout(
      heights = c(1, 0.8)
    )
  
  composite_frame <- (
    network_plot |
      right_column
  ) +
    plot_layout(
      widths = c(1.45, 1),
      guides = "collect"
    ) +
    plot_annotation(
      title = "Storm Pulse Through a Synthetic Stream Network",
      subtitle = paste(
        "Redwood Creek Watershed | 175.34 km?? | December 2022",
        date_line,
        sep = "\n"
      ),
      caption = paste0(
        "Lag time: ",
        round(lag_time_hours, 2),
        " hours between maximum observed precipitation ",
        "and peak observed discharge."
      ),
      theme = theme(
        plot.title = element_text(
          size = 22,
          face = "bold",
          color = "#173F5F",
          hjust = 0
        ),
        plot.subtitle = element_text(
          size = 12,
          color = "grey35",
          hjust = 0
        ),
        plot.caption = element_text(
          size = 10,
          color = "grey45",
          hjust = 0
        ),
        legend.position = "bottom",
        legend.box = "horizontal",
        legend.direction = "horizontal",
        legend.justification = "left",
        plot.margin = margin(
          t = 15,
          r = 15,
          b = 15,
          l = 15
        )
      )
    )
  
  if (test_mode) {
    
    frame_paths[i] <- test_frame_output
    
  } else {
    
    frame_paths[i] <- file.path(
      frame_directory,
      sprintf(
        "frame_%04d.png",
        i
      )
    )
  }
  
  ggsave(
    filename = frame_paths[i],
    plot = composite_frame,
    width = 16,
    height = 9,
    units = "in",
    dpi = 150,
    bg = "white"
  )
  
  cat(
    "Created frame",
    i,
    "of",
    length(frame_times_to_process),
    "\n"
  )
}

# ------------------------------------------------------------
# 12. Export test frame or assemble MP4
# ------------------------------------------------------------

if (test_mode) {
  
  cat(
    "\nTest frame created:\n",
    test_frame_output,
    "\n",
    sep = ""
  )
  
} else {
  
  selected_frame_paths <- frame_paths[
    frame_times >= animation_start
  ]
  
  av::av_encode_video(
    input = selected_frame_paths,
    output = output_mp4,
    framerate = 1
  )
  
  cat(
    "\nMP4 animation created:\n",
    output_mp4,
    "\n",
    sep = ""
  )
}