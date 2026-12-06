# Google endpoint dependencies

Navapp currently uses undocumented Google web endpoints without a Google Maps Platform API key.
They are not stable public APIs; Google may change their request format, access rules, or availability
without notice. The app identifies itself honestly as Navapp-iOS/0.9.0 and no longer sends
Chrome/Windows browser-identification headers.

| Feature | Endpoint family | Dependency |
|---|---|---|
| Google place search | google.com/search?tbm=map | GoogleClient.search |
| Search suggestions while typing | google.com/s?tbm=map | GoogleClient.suggest |
| Google route options and traffic-aware ETA | google.com/maps/preview/directions | GoogleClient.directions |
| Finding a Street View panorama | maps.googleapis.com/$rpc/.../SingleImageSearch | StreetView.find |
| Street View thumbnails and 360° image tiles | streetviewpixels-pa.googleapis.com/v1/thumbnail and /v1/tile | StreetView.thumbnailURL, StreetView.tileURL, PanoramaViewer |

Apple MapKit rendering, the local OpenStreetMap router, locally cached OSM data, and Waze data
sources are separate from these Google web endpoints. Google-dependent features can fail or
change independently; do not treat them as guaranteed service-level integrations.
