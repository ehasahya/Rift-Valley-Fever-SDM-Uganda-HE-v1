// =============================================================================
// MODIS Land Cover (MCD12Q1 v061) — Uganda — 2013 to 2024
// =============================================================================
// Dataset   : MODIS/061/MCD12Q1
// Band      : LC_Type1 (IGBP 17-class scheme, pixel values 1–17)
// Resolution: 500 m — native and lowest available for this product
// Temporal  : Annual (one image per year which is the smallest cadence for MCD12Q1)
// CRS       : EPSG:4326 (WGS84)
// Output    : One GeoTIFF per year exported to your Google Drive
//
// HOW TO USE
// ----------
// 1. Open https://code.earthengine.google.com
// 2. Paste this entire script into the code editor
// 3. Click "Run" — the map will load and export tasks will appear
//    in the Tasks tab (top-right). Click "RUN" on each task to confirm.
// =============================================================================


// ── 1. Load Uganda boundary ───────────────────────────────────────────────────
// LSIB_SIMPLE is a public GEE dataset, no upload needed.
var uganda = ee.FeatureCollection('USDOS/LSIB_SIMPLE/2017')
  .filter(ee.Filter.eq('country_na', 'Uganda'))
  .geometry();

// Verify the boundary loaded correctly by printing to Console
print('Uganda geometry type:', uganda.type());
Map.centerObject(uganda, 6);
Map.addLayer(
  ee.Image().paint(ee.FeatureCollection('USDOS/LSIB_SIMPLE/2017')
    .filter(ee.Filter.eq('country_na', 'Uganda')), 1, 2),
  {palette: ['red']},
  'Uganda boundary'
);


// ── 2. Load the MODIS Land Cover ImageCollection ───────────────────────────────
var lcCollection = ee.ImageCollection('MODIS/061/MCD12Q1');


// ── 3. IGBP Land Cover palette (17 classes) for map visualisation ─────────────
// Class values 1–17 per the IGBP scheme
var igbpPalette = [
  '05450a', // 1  Evergreen needleleaf forest
  '086a10', // 2  Evergreen broadleaf forest
  '54a708', // 3  Deciduous needleleaf forest
  '78d203', // 4  Deciduous broadleaf forest
  '009900', // 5  Mixed forest
  'c6b044', // 6  Closed shrubland
  'dcd159', // 7  Open shrubland
  'dade48', // 8  Woody savanna
  'fbff13', // 9  Savanna
  'b6ff05', // 10 Grassland
  '27ff87', // 11 Permanent wetland
  'c24f44', // 12 Cropland
  'a5a5a5', // 13 Urban and built-up
  'ff6d4c', // 14 Cropland/natural vegetation mosaic
  '69fff8', // 15 Snow and ice
  'f9ffa4', // 16 Barren or sparsely vegetated
  '1c0dff'  // 17 Water bodies
];

var visParams = {min: 1, max: 17, palette: igbpPalette};


// ── 4. Configuration ──────────────────────────────────────────────────────────
var startYear   = 2013;
var endYear     = 2024;   // inclusive; script skips years not yet in catalog
var driveFolder = 'MODIS_LandCover_Uganda';
var scaleMetre  = 500;    // 500 m = native MODIS LC pixel size
var crs         = 'EPSG:4326';


// ── 5. Loop: filter, clip, preview, and export one image per year ─────────────
//
//   Export region is set explicitly to the Uganda geometry so GEE
//   does not fall back to the full image footprint (global tile).

for (var year = startYear; year <= endYear; year++) {

  var start = year       + '-01-01';
  var end   = (year + 1) + '-01-01';  // exclusive upper bound

  // Filter to this year
  var filtered = lcCollection.filterDate(start, end);

  // Check size — print to Console so you can see if any year is missing
  print('Year ' + year + ' — image count:', filtered.size());

  // Select band and clip to Uganda
  var image = filtered
    .select('LC_Type1')
    .first()
    .clip(uganda);

  // Add to map (only the most recent year is visually on top)
  Map.addLayer(
    image,
    visParams,
    'LC ' + year,
    false    // layers off by default; toggle on individually in Layers panel
  );

  // Submit export task to Google Drive
  Export.image.toDrive({
    image          : image,
    description    : 'Uganda_LC_Type1_' + year,   // task name in Tasks tab
    folder         : driveFolder,
    fileNamePrefix : 'Uganda_LC_Type1_' + year,
    region         : uganda,
    scale          : scaleMetre,
    crs            : crs,
    maxPixels      : 1e10,
    fileFormat     : 'GeoTIFF'
  });

}

// Turn on the most recent available year by default for a quick visual check
var preview = lcCollection
  .filterDate('2023-01-01', '2024-01-01')
  .select('LC_Type1')
  .first()
  .clip(uganda);

Map.addLayer(preview, visParams, 'LC 2023 (preview — ON)', true);

print('Done. Go to the Tasks tab and click RUN on each export task.');
print('Files will appear in Google Drive folder: ' + driveFolder);
