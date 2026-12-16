# ============================================================
# Inspect fields in Redwood Creek stream GeoPackage
# ============================================================

if (!requireNamespace("sf", quietly = TRUE)) {
  install.packages("sf")
}

if (!requireNamespace("dplyr", quietly = TRUE)) {
  install.packages("dplyr")
}

library(sf)
library(dplyr)

gpkg_file <- paste0(
  "/Users/Rachel/Documents/SDSU Work/GEOG 576/",
  "Final_Project/Redwood Creek Final Project/",
  "network/synthetic_stream_network/",
  "Redwood_Creek_Synthetic_Streams.gpkg"
)

# Check that the GeoPackage exists
if (!file.exists(gpkg_file)) {
  stop("The GeoPackage file was not found. Check the file path.")
}

# List layers in the GeoPackage
cat("\nGeoPackage layers:\n")
layer_info <- st_layers(gpkg_file)
print(layer_info)

# Use the first layer
stream_layer_name <- layer_info$name[1]

cat("\nReading layer:\n")
print(stream_layer_name)

stream_network <- st_read(
  gpkg_file,
  layer = stream_layer_name,
  quiet = TRUE
)

# Print field names
cat("\nActual field names used by R:\n")
print(names(stream_network))

# Print geometry type and coordinate system
cat("\nGeometry type:\n")
print(unique(st_geometry_type(stream_network)))

cat("\nCoordinate reference system:\n")
print(st_crs(stream_network))

# Print field classes, missing values, and unique values
stream_attributes <- st_drop_geometry(stream_network)

field_inventory <- tibble(
  field_name = names(stream_attributes),
  data_type = vapply(
    stream_attributes,
    function(x) class(x)[1],
    character(1)
  ),
  number_missing = vapply(
    stream_attributes,
    function(x) sum(is.na(x)),
    numeric(1)
  ),
  number_unique = vapply(
    stream_attributes,
    function(x) dplyr::n_distinct(x),
    numeric(1)
  )
)

cat("\nField inventory:\n")
print(field_inventory)

# Print the first 10 records
cat("\nFirst 10 records:\n")
print(head(stream_attributes, 10))

# Print summaries of the key fields
key_fields <- intersect(
  c(
    "arcid",
    "from_node",
    "to_node",
    "gridcode",
    "length_m"
  ),
  names(stream_attributes)
)

cat("\nSummary of key fields:\n")
print(summary(stream_attributes[key_fields]))

# Save field inventory
dir.create(
  "outputs/tables",
  showWarnings = FALSE,
  recursive = TRUE
)

write.csv(
  field_inventory,
  "outputs/tables/stream_network_field_inventory.csv",
  row.names = FALSE
)

cat(
  "\nField inventory saved to:\n",
  "outputs/tables/stream_network_field_inventory.csv\n",
  sep = ""
)