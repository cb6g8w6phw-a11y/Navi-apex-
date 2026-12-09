# Navi Apex — native iPhone app

This directory contains the clean native iOS application foundation.

- SwiftUI application shell
- MapLibre Native map renderer
- Core Location service
- A dedicated map screen and development map style

The map style currently points to OpenFreeMap's public Liberty style for development only. It is not a production service commitment. Before release, choose a tile provider and document its terms, quotas, attribution and offline support.

No routing engine or turn-by-turn guidance is wired in yet. Those are the next milestone; this first foundation only establishes the app shell, map rendering and location lifecycle.
