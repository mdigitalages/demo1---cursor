---
name: Combined Train Path Snapping and MyRapid Alignment
overview: Fix train icons snapping to rail paths (path sync, MRT fixes, line normalization) and align train live data with MyRapid via GTFS Static (timetable, headways). Both plans share rail_simulator, train.py, RouteMap, and RouteResult; GTFS Static also improves MRT path ordering.
todos:
  - id: rail-paths-api
    content: Add GET /api/v1/train/rail-paths endpoint; frontend fetches and uses for Polyline + snapping
    status: completed
  - id: mrt-path-fix
    content: Fix MRT Kajang and MRT Putrajaya paths (RAIL_STATIONS or reorder RAIL_LINE_PATHS_RAW)
    status: pending
  - id: normalize-line-keys
    content: Expand normalizeTrainLineKey with KGL, PYL, LRT variants
    status: completed
  - id: gtfs-static
    content: Create gtfs_rail_client.py; fetch and parse rapid-rail-kl; cache timetable data
    status: pending
  - id: gtfs-mrt-stations
    content: Use GTFS stops.txt to improve MRT path station ordering (optional enhancement)
    status: pending
  - id: rail-simulator-headways
    content: Use GTFS-derived headways in rail_simulator when available
    status: pending
  - id: timetable-api
    content: Add GET /api/v1/train/timetable endpoint
    status: pending
  - id: gtfs-realtime
    content: Optional GTFS Realtime source for live positions (fallback chain)
    status: pending
  - id: frontend-timetable
    content: Add LRT timetable section or link in RouteResult
    status: pending
  - id: loading-bars
    content: Add loading bar for both "Show all trains" and "Show all buses" checkboxes
    status: pending
  - id: bus-eta-display
    content: Ensure bus ETA is shown when live data available (e.g. "Bus arriving in X min")
    status: pending
  - id: from-to-dropdown-fix
    content: Fix from/to dropdown (origin and destination autocomplete) in TransitDirections
    status: pending
  - id: traffic-predictions-transit
    content: Fix Traffic Predictions transit; align with Transit Directions estimation time
    status: pending
  - id: traffic-predictions-gemini
    content: Use Gemini AI for Traffic Predictions (analyze route data, generate predictions)
    status: pending
isProject: true
---

# Combined Plan: Train Path Snapping + MyRapid Alignment

## How to run the app (if Plan Build doesn’t start)

Run these in **two separate terminals**:

**Terminal 1 – Backend**

```bash
cd fdemo1
python start_server.py
```

(Or: `python -m uvicorn src.api.main:app --host 0.0.0.0 --port 8000`)

**Terminal 2 – Frontend**

```bash
cd tidy-up
npm install
npm run dev
```

Then open **[http://localhost:8080](http://localhost:8080)** (or the URL shown). API: [http://localhost:8000](http://localhost:8000)

---

This plan merges two efforts:

1. **Path Snapping** — Train icons must stick to the correct rail path (AGL, KJL, SPL, MRT Kajang, MRT Putrajaya, Monorail)
2. **MyRapid Alignment** — Train data and timetable must align with [https://myrapid.com.my/bus-train/rapid-kl/lrt/](https://myrapid.com.my/bus-train/rapid-kl/lrt/)

---

## Shared Context


| Concern               | Path Snapping                                                  | MyRapid Alignment                        |
| --------------------- | -------------------------------------------------------------- | ---------------------------------------- |
| **rail_simulator.py** | Path definitions; MRT sparse/out-of-order                      | Headways; GTFS-derived schedules         |
| **train.py**          | Add `/rail-paths`                                              | Add `/timetable`; optional GTFS Realtime |
| **RouteMap.tsx**      | Use API paths for Polyline + snapping; `normalizeTrainLineKey` | —                                        |
| **RouteResult.tsx**   | Fetch rail paths when showAllTrains                            | Timetable section                        |
| **GTFS Static**       | Can provide MRT station coords for path ordering               | Timetable, headways                      |


---

## Implementation Phases

### Phase 1: Path Sync (Path Snapping)

**Goal:** Backend and frontend use the same rail paths so train icons snap correctly.

1. **Add `GET /api/v1/train/rail-paths`** in [train.py](fdemo1/src/api/routes/train.py)
  - Return `{ "agl": [[lat,lng],...], "kjl": [...], "spl": [...], "mrt kajang": [...], "mrt putrajaya": [...], "monorail": [...] }` from `rail_simulator.RAIL_LINE_PATHS`
  - Export `get_rail_paths()` or ensure `RAIL_LINE_PATHS` is importable
2. **Frontend uses API paths** in [RouteMap.tsx](tidy-up/src/components/transit/RouteMap.tsx)
  - When `liveTrains` is present, fetch rail paths from API (or RouteResult fetches and passes down)
  - Use API paths for both Polyline track rendering and `nearestPointOnPath` snapping
  - Fallback to existing `RAIL_LINE_PATHS` if API fails
3. **Expand `normalizeTrainLineKey`** in [RouteMap.tsx](tidy-up/src/components/transit/RouteMap.tsx)
  - Add: `"kgl"` → `"mrt kajang"`, `"pyl"` → `"mrt putrajaya"`
  - Ensure `"lrt ampang"`, `"lrt kelana"`, `"lrt sri petaling"` map to agl, kjl, spl

### Phase 1a: Loading Bars for Checkboxes

**Goal:** Show a loading bar above the route map when either "Show all trains" or "Show all buses" is checked and data is being fetched.

- **Trains:** Already has `trainsLoading` and a loading bar in [RouteMap.tsx](tidy-up/src/components/transit/RouteMap.tsx) (lines 1320–1332). When Phase 1 adds rail-paths fetch, ensure loading stays true until both `live-vehicles` and `rail-paths` complete.
- **Buses:** Add `busesLoading` state in [RouteResult.tsx](tidy-up/src/components/transit/RouteResult.tsx); set `true` when fetch starts, `false` when done. Pass `busesLoading` to RouteMap. In [RouteMap.tsx](tidy-up/src/components/transit/RouteMap.tsx), add a loading bar for buses (same style as trains: "Loading buses…" with animated bar).
- **Combined:** When both checkboxes are on, show a single loading bar that stays visible until both trains and buses are loaded (or show "Loading trains and buses…" when both are fetching).

**Files:** [RouteResult.tsx](tidy-up/src/components/transit/RouteResult.tsx), [RouteMap.tsx](tidy-up/src/components/transit/RouteMap.tsx), add `loadingBuses` translation key in i18n locales.

### Phase 1b: Bus ETA Estimation Display

**Goal:** Show bus arrival estimation (e.g. "Bus arriving in X min") whenever live data is available.

- **Current state:** Live bus data already provides ETA via `arrivals` (from `/api/v1/bus/arrivals`) and `arrivalsByRoute`. Step labels and map popups show "Bus arrives in X min" when `rapidkl_bus_info` or `arrivalsByRoute` has data.
- **Enhancements:**
  1. **Wording:** Add/use translation key `busArrivingIn` (e.g. "Bus arriving in X min") for consistency with user expectation. Current `busArrivesIn` ("Bus arrives in") is similar; optionally add variant "Bus arriving in X min" for map popups and step cards.
  2. **Step cards:** Ensure each bus step shows ETA prominently when expanded — e.g. "Bus 300 arriving in 3 min" in the step detail. [RouteResult.tsx](tidy-up/src/components/transit/RouteResult.tsx) already shows arrivals in expanded steps (lines 547–575); verify it's visible and uses the chosen wording.
  3. **Map bus icons:** When "Show all buses" or route buses are shown, each bus popup should display "Bus arriving in X min" when `arrivalsByRoute` has a match for that `bus_no`. Currently done for route buses; for `_all` buses we may not have arrivals (no stop context). For buses on the user's route, ensure ETA is always shown when available.
  4. **Fallback:** When ETA is unavailable (Redis down, no producer), show "Live position" or similar without misleading "X min" — current behavior is acceptable.

**Files:** [RouteResult.tsx](tidy-up/src/components/transit/RouteResult.tsx), [RouteMap.tsx](tidy-up/src/components/transit/RouteMap.tsx), i18n locales (`busArrivingIn` or reuse `busArrivesIn`).

### Phase 1c: Fix From/To Dropdown (Origin & Destination)

**Goal:** Fix the autocomplete dropdown for "From" and "To" inputs in the transit directions form.

- **Location:** [TransitDirections.tsx](tidy-up/src/pages/TransitDirections.tsx) — origin and destination inputs with autocomplete suggestions (lines 418–621).
- **Common issues to address:**
  1. **Dropdown clipping:** The suggestion list may be clipped by parent `overflow: hidden` (e.g. Card, main, or scroll container). Use Radix `Popover` with `Portal` so the dropdown renders outside the DOM hierarchy and is not clipped.
  2. **Z-index / stacking:** Ensure dropdown appears above other content (currently `z-[9999]`); verify no stacking-context parent causes it to render behind.
  3. **Labels:** Ensure "From" and "To" labels (`common.from`, `common.to`) display correctly and are accessible (proper `htmlFor` / `id` linkage).
  4. **Mobile / small screens:** Dropdown may overflow viewport; consider max-height, scroll, or positioning adjustments.
- **Implementation:** Replace inline `absolute` dropdown with `Popover` + `Portal` from `@/components/ui/popover` (or add if missing); anchor to the input; render suggestions in portal.

**Files:** [TransitDirections.tsx](tidy-up/src/pages/TransitDirections.tsx), possibly [popover.tsx](tidy-up/src/components/ui/popover.tsx) if using Radix Popover.

### Phase 1d: Traffic Predictions (Transit) — Align with Transit Directions

**Goal:** Fix Traffic Predictions transit and ensure transit time matches Transit Directions estimation.

- **Current state:**
  - **Traffic Predictions** uses `/routing/compare` → `transit.duration_minutes` from `get_route(origin, dest, "transit")`
  - **Transit Directions** uses `/routing/route/detailed-transit` → `duration_minutes` from `get_detailed_transit_route`
  - These can differ if they use different code paths (e.g. Google vs simulated, or different transit modes)
- **Backend alignment:** Ensure `compare_modes` uses the same transit duration as Transit Directions. Option: have `compare_modes` call `get_detailed_transit_route` for transit instead of `get_route` when available, so both return identical duration.
- **Dashboard RouteInput:** Use the same location search (e.g. `/routing/search`) as Transit Directions so origin/destination resolve to the same IDs. Currently [RouteInput](tidy-up/src/components/dashboard/RouteInput.tsx) uses `searchLocations`; [Dashboard](tidy-up/src/pages/Dashboard.tsx) passes mock suggestions (`${origin} Downtown`, etc.) — replace with real search or ensure `useTrafficPredictions` resolves origin/destination consistently.
- **Transit card link:** Add "View Transit Directions" link on the Transit prediction card that navigates to Transit Directions with the same origin/destination pre-filled, so users can compare prediction with actual step-by-step directions.
- **Fallback:** When compare fails, use mock data; ensure mock transit time is realistic (e.g. 40–75 min range) and document that it's estimated.

**Files:** [fdemo1/src/api/routes/routing.py](fdemo1/src/api/routes/routing.py) (compare_modes), [fdemo1/src/ingestion/route_client.py](fdemo1/src/ingestion/route_client.py), [useTrafficPredictions.ts](tidy-up/src/hooks/useTrafficPredictions.ts), [PredictionCard.tsx](tidy-up/src/components/dashboard/PredictionCard.tsx), [Dashboard.tsx](tidy-up/src/pages/Dashboard.tsx) / [RouteInput.tsx](tidy-up/src/components/dashboard/RouteInput.tsx).

### Phase 1e: Traffic Predictions — Gemini AI Integration

**Goal:** Use Google Gemini AI to generate traffic predictions from route data (driving, transit, weather).

- **Flow:**
  1. Backend fetches compare data (driving time, transit time, congestion) + weather
  2. Send structured prompt to Gemini with: origin, destination, driving duration, transit duration, weather, current time
  3. Gemini returns: recommended mode, congestion prediction, contributing factors, confidence, short insight
  4. Frontend displays AI-generated prediction in PredictionCard
- **Backend:**
  - Add `POST /api/v1/predictions/ai` or extend compare response with `ai_prediction` when `GEMINI_API_KEY` is set
  - New module: `fdemo1/src/services/gemini_predictor.py` — call Gemini API with route data, parse structured JSON response
  - Use `google-genai` SDK: `pip install google-genai`
  - Prompt: "You are a traffic prediction assistant for Kuala Lumpur. Given: origin X, destination Y, driving time A min, transit time B min, weather Z. Recommend best mode (driving/transit), suggest congestion level (1–10), list 2–4 factors, confidence %, and a one-sentence insight. Return JSON: { recommended_mode, congestion_index, factors, confidence, insight }."
- **Frontend:**
  - [useTrafficPredictions.ts](tidy-up/src/hooks/useTrafficPredictions.ts): call new AI endpoint when available; merge with compare data
  - [PredictionCard.tsx](tidy-up/src/components/dashboard/PredictionCard.tsx): show AI insight (e.g. "Gemini suggests transit — 5 min faster and less traffic"); add "AI" badge when prediction is from Gemini
- **Fallback:** When `GEMINI_API_KEY` is not set or API fails, use existing compare + mock logic (no AI).
- **Config:** Add `GEMINI_API_KEY` to `.env`; document in README.

**Files:** [fdemo1/src/services/gemini_predictor.py](fdemo1/src/services/gemini_predictor.py) (create), [fdemo1/src/api/routes/](fdemo1/src/api/routes/) (predictions or routing), [fdemo1/requirements.txt](fdemo1/requirements.txt) (add `google-genai`), [useTrafficPredictions.ts](tidy-up/src/hooks/useTrafficPredictions.ts), [PredictionCard.tsx](tidy-up/src/components/dashboard/PredictionCard.tsx).

### Phase 2: Fix MRT Paths (Path Snapping)

**Goal:** MRT Kajang and MRT Putrajaya paths follow actual track geometry.

- Add `RAIL_STATIONS` entries for `"mrt kajang"` and `"mrt putrajaya"` in [rail_simulator.py](fdemo1/src/ingestion/rail_simulator.py) and [RouteMap.tsx](tidy-up/src/components/transit/RouteMap.tsx) with station coordinates in correct route order (Kwasa Damansara → Kajang, Kwasa Damansara → Putrajaya Sentral)
- Use `buildPathThroughStations` / `_insert_stations` so path follows stations
- Alternatively: reorder points in `RAIL_LINE_PATHS_RAW["mrt kajang"]` and `RAIL_LINE_PATHS_RAW["mrt putrajaya"]`

### Phase 3: GTFS Static Integration (MyRapid Alignment)

**Goal:** Access official timetable data from data.gov.my.

1. **Create `fdemo1/src/ingestion/gtfs_rail_client.py`**
  - Fetch `https://api.data.gov.my/gtfs-static/prasarana?category=rapid-rail-kl` (ZIP)
  - Parse `routes.txt`, `stop_times.txt`, `trips.txt`, `stops.txt` (stdlib `zipfile` + `csv`)
  - Map `route_id` to line names: Kelana Jaya, Sri Petaling, Ampang
  - Cache in memory with TTL (e.g. 24h)
  - Expose: timetable summary (first/last train, headway by time-of-day)
2. **Optional: Use GTFS for MRT station ordering**
  - GTFS rapid-rail-kl may include MRT; if so, extract station coords from `stops.txt` + `shapes.txt` to improve MRT path order
  - If rapid-rail-kl is LRT-only, keep manual MRT station fixes from Phase 2

### Phase 4: Rail Simulator + Timetable API (MyRapid Alignment)

1. **Improve [rail_simulator.py](fdemo1/src/ingestion/rail_simulator.py)**
  - When GTFS Static is available, use derived headways (3 min peak, 7–12 min off-peak) instead of fixed 240s
  - Map line keys: `kjl` ↔ Kelana Jaya, `spl` ↔ Sri Petaling, `agl` ↔ Ampang
  - Fallback to `HEADWAY_SECONDS = 240` when GTFS not loaded
2. **Add `GET /api/v1/train/timetable?line=kelana_jaya|sri_petaling|ampang`** in [train.py](fdemo1/src/api/routes/train.py)
  - Returns: `{ line, stations, headway_minutes, first_train, last_train, schedule_summary }`
  - If `line` omitted, return list of available lines

### Phase 5: Optional GTFS Realtime (MyRapid Alignment)

- Add optional source: `GET https://api.data.gov.my/gtfs-realtime/vehicle-position/prasarana?category=rapid-rail-kl`
- Requires `gtfs-realtime-bindings` in [requirements.txt](fdemo1/requirements.txt)
- Priority: MTREC (if configured) > data.gov.my GTFS Realtime > simulated
- Note: rapid-rail-kl realtime is "not yet stable"; graceful fallback to simulation

### Phase 6: Frontend Timetable (MyRapid Alignment)

- Add LRT timetable section or "View timetable" link in [RouteResult.tsx](tidy-up/src/components/transit/RouteResult.tsx)
- Option A: Embedded timetable (line selector, headway, first/last train, link to MyRapid)
- Option B: Link to [https://myrapid.com.my/bus-train/rapid-kl/lrt/](https://myrapid.com.my/bus-train/rapid-kl/lrt/) (minimal)

---

## Execution Order

```mermaid
flowchart LR
    P1[Phase 1: Path Sync]
    P2[Phase 2: MRT Paths]
    P3[Phase 3: GTFS Static]
    P4[Phase 4: Simulator + Timetable API]
    P5[Phase 5: GTFS Realtime]
    P6[Phase 6: Frontend Timetable]
    P1 --> P2
    P2 --> P3
    P3 --> P4
    P4 --> P5
    P4 --> P6
```



- **Phase 1** includes loading bar for trains (already exists); **Phase 1a** adds loading bar for buses; **Phase 1b** ensures bus ETA ("Bus arriving in X min") is shown when live data is available; **Phase 1c** fixes from/to autocomplete dropdown; **Phase 1d** fixes Traffic Predictions transit and aligns with Transit Directions; **Phase 1e** adds Gemini AI for Traffic Predictions
- **Phase 1–2** fix snapping immediately; no new data sources
- **Phase 3** adds GTFS; Phase 4 uses it for headways and timetable
- **Phase 5** is optional; Phase 6 can proceed after Phase 4

---

## Combined Data Flow

```mermaid
flowchart TB
    subgraph Backend
        GTFSStatic[GTFS Static API]
        GTFSClient[gtfs_rail_client]
        RailSim[rail_simulator]
        TrainAPI[train.py]
        PathAPI[/rail-paths]
        TimetableAPI[/timetable]
        LiveAPI[/live-vehicles]
        GTFSClient -->|parse ZIP| GTFSStatic
        RailSim -->|paths| PathAPI
        RailSim -->|headways| GTFSClient
        TrainAPI --> PathAPI
        TrainAPI --> TimetableAPI
        TrainAPI --> LiveAPI
        LiveAPI --> MTREC[MTREC]
        LiveAPI --> GTFSRealtime[GTFS Realtime]
        LiveAPI --> RailSim
        TimetableAPI --> GTFSClient
    end
    subgraph Frontend
        RouteResult[RouteResult]
        RouteMap[RouteMap]
        RouteResult -->|showAllTrains| FetchPaths[fetch rail-paths]
        RouteResult -->|showAllTrains| FetchLive[fetch live-vehicles]
        RouteResult -->|timetable| FetchTimetable[fetch timetable]
        FetchPaths --> RouteMap
        FetchLive --> RouteMap
        RouteMap -->|draw track + snap| Polyline[Polyline]
        RouteMap -->|train icons| TrainIcons[Train icons]
    end
```



---

## Files Summary


| File                                                                                                       | Path Snapping                                                                | MyRapid                                                      |
| ---------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- | ------------------------------------------------------------ |
| [fdemo1/src/api/routes/train.py](fdemo1/src/api/routes/train.py)                                           | Add `/rail-paths`                                                            | Add `/timetable`; optional GTFS Realtime                     |
| [fdemo1/src/ingestion/rail_simulator.py](fdemo1/src/ingestion/rail_simulator.py)                           | Export paths; MRT stations                                                   | GTFS headways                                                |
| [fdemo1/src/ingestion/gtfs_rail_client.py](fdemo1/src/ingestion/gtfs_rail_client.py)                       | —                                                                            | Create                                                       |
| [tidy-up/src/components/transit/RouteMap.tsx](tidy-up/src/components/transit/RouteMap.tsx)                 | Fetch paths; snap; normalizeTrainLineKey; busesLoading bar; bus ETA in popup | —                                                            |
| [tidy-up/src/components/transit/RouteResult.tsx](tidy-up/src/components/transit/RouteResult.tsx)           | Fetch rail paths; busesLoading; bus ETA in step cards                        | Timetable section; loading bar; "Bus arriving in X min"      |
| [fdemo1/requirements.txt](fdemo1/requirements.txt)                                                         | —                                                                            | gtfs-realtime-bindings; google-genai (Gemini)                |
| [fdemo1/src/services/gemini_predictor.py](fdemo1/src/services/gemini_predictor.py)                         | —                                                                            | Create — Gemini AI for Traffic Predictions                   |
| [tidy-up/src/pages/TransitDirections.tsx](tidy-up/src/pages/TransitDirections.tsx)                         | —                                                                            | Fix from/to dropdown (Popover/Portal)                        |
| [tidy-up/src/pages/Dashboard.tsx](tidy-up/src/pages/Dashboard.tsx)                                         | —                                                                            | Traffic Predictions transit alignment                        |
| [tidy-up/src/hooks/useTrafficPredictions.ts](tidy-up/src/hooks/useTrafficPredictions.ts)                   | —                                                                            | Use same transit duration as directions                      |
| [tidy-up/src/components/dashboard/PredictionCard.tsx](tidy-up/src/components/dashboard/PredictionCard.tsx) | —                                                                            | "View Transit Directions" link; AI insight badge when Gemini |
| [fdemo1/src/api/routes/routing.py](fdemo1/src/api/routes/routing.py)                                       | —                                                                            | compare_modes use detailed-transit for transit               |


---

## Final Checklist / Verification

Run through this checklist after implementation to ensure everything works as expected.

### Backend


| Check                                       | How to verify                                                                                                       |
| ------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `/api/v1/train/rail-paths` returns paths    | `curl http://localhost:8000/api/v1/train/rail-paths` → JSON with agl, kjl, spl, mrt kajang, mrt putrajaya, monorail |
| `/api/v1/train/live-vehicles` works         | Returns vehicles (simulated or MTREC); no 500                                                                       |
| `/api/v1/train/timetable?line=kelana_jaya`  | Returns timetable data when GTFS loaded                                                                             |
| `/api/v1/bus/arrivals?route=X&stop_id=Y`    | Returns arrivals when Redis populated                                                                               |
| `/api/v1/bus/live-vehicles?route=X`         | Returns vehicles when Socket.IO connector running                                                                   |
| `/api/v1/routing/compare` transit duration  | Matches `/api/v1/routing/route/detailed-transit` for same origin/dest                                               |
| `/api/v1/predictions/ai` or compare with AI | Returns AI prediction when GEMINI_API_KEY set                                                                       |
| GTFS Static fetch                           | gtfs_rail_client fetches rapid-rail-kl ZIP; no crash                                                                |


### Transit Directions


| Check                       | How to verify                                                   |
| --------------------------- | --------------------------------------------------------------- |
| From/To dropdown visible    | Type 2+ chars in origin; suggestions appear; not clipped        |
| From/To dropdown selectable | Click suggestion; value fills; dropdown closes                  |
| Swap button                 | Swaps origin and destination                                    |
| Get Directions              | Returns route with steps; map shows polyline                    |
| Show all trains             | Checkbox on; loading bar; train icons on rail paths             |
| Show all buses              | Checkbox on; loading bar; bus icons on map                      |
| Train icons on correct path | AGL orange on AGL track; KJL red on KJL; no wrong-line snapping |
| Bus ETA in step             | Bus step shows "Bus arriving in X min" when live data           |
| Bus ETA in popup            | Click bus icon; popup shows ETA                                 |
| LRT timetable               | Link or section visible when route has LRT                      |


### Traffic Predictions (Dashboard)


| Check                                   | How to verify                                                  |
| --------------------------------------- | -------------------------------------------------------------- |
| Origin/destination search               | Type 2+ chars; real suggestions from /routing/search           |
| Get Predictions                         | Driving + Transit cards appear                                 |
| Transit time matches Transit Directions | Same origin/dest: Transit card time ≈ Transit Directions total |
| View Transit Directions link            | Transit card has link; navigates with origin/dest pre-filled   |
| Gemini AI prediction                    | When GEMINI_API_KEY set: AI badge, insight text on card        |
| Fallback without Gemini                 | Predictions still show when API key missing                    |


### Map & Rail


| Check                     | How to verify                                                            |
| ------------------------- | ------------------------------------------------------------------------ |
| Rail paths drawn          | Colored polylines for AGL, KJL, SPL, MRT Kajang, MRT Putrajaya, Monorail |
| Train icons snap to track | No floating off path; correct line color per train                       |
| MRT Kajang path           | Follows Kwasa Damansara → Kajang; no jumps                               |
| MRT Putrajaya path        | Follows Kwasa Damansara → Putrajaya Sentral; no jumps                    |
| Line normalization        | MTREC "KGL" → mrt kajang; "PYL" → mrt putrajaya                          |


### Loading & UX


| Check              | How to verify                                        |
| ------------------ | ---------------------------------------------------- |
| Trains loading bar | Shows "Loading trains…" when Show all trains checked |
| Buses loading bar  | Shows "Loading buses…" when Show all buses checked   |
| Both loading       | When both checked, single bar until both done        |
| No layout shift    | Dropdowns don't cause scroll/jump                    |


### Quick Smoke Test (5 min)

1. Start backend (`uvicorn` or `gunicorn`) and frontend (`npm run dev`)
2. Open Transit Directions; enter "KLCC" → "Sunway Pyramid"; get directions
3. Enable "Show all trains"; verify loading bar then train icons on tracks
4. Enable "Show all buses"; verify loading bar then bus icons (if Redis populated)
5. Open Dashboard; enter same origin/dest; get predictions
6. Verify Transit card time close to Transit Directions total
7. If GEMINI_API_KEY set, verify AI insight on card

### Automated Tests (Optional)

- **Backend:** `pytest fdemo1/tests/` — add tests for `/rail-paths`, `/timetable`, compare transit alignment, gemini_predictor
- **Frontend:** `npm test` or Playwright — TransitDirections form, RouteResult checkboxes, PredictionCard

---

## FULL VERIFICATION — Ensure Everything Works

Run this full verification before marking the plan complete or deploying. Each section has explicit steps, expected results, and pass/fail criteria. **Do not skip steps.**

---

### Part 1: Prerequisites & Environment


| Step | Action                                                                       | Expected Result                                                                 | Pass? |
| ---- | ---------------------------------------------------------------------------- | ------------------------------------------------------------------------------- | ----- |
| 1.1  | `cd fdemo1 && python -m uvicorn src.api.main:app --host 0.0.0.0 --port 8000` | Server starts; no traceback; "Uvicorn running"                                  | [ ]   |
| 1.2  | `curl -s http://localhost:8000/health`                                       | `{"status":"healthy",...}`; HTTP 200                                            | [ ]   |
| 1.3  | `cd tidy-up && npm run dev` (or `npm run build`)                             | Frontend starts; no build errors                                                | [ ]   |
| 1.4  | Open `http://localhost:5173` (or built port)                                 | App loads; no blank screen; no console errors (F12)                             | [ ]   |
| 1.5  | Check `.env` in fdemo1                                                       | `GOOGLE_MAPS_API_KEY` present; optional `GEMINI_API_KEY`, `MTREC_TRAIN_API_URL` | [ ]   |
| 1.6  | If using bus live data: `redis-cli ping`                                     | `PONG`                                                                          | [ ]   |


---

### Part 2: Backend API Verification (curl/Postman)

Run each command; verify response structure and status.


| Step | Command                                                                                                                                      | Expected Response                                                                                                  | Pass? |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ | ----- |
| 2.1  | `curl -s http://localhost:8000/api/v1/train/rail-paths`                                                                                      | JSON with keys: `agl`, `kjl`, `spl`, `mrt kajang`, `mrt putrajaya`, `monorail`; each value is array of `[lat,lng]` | [ ]   |
| 2.2  | `curl -s http://localhost:8000/api/v1/train/live-vehicles`                                                                                   | JSON with `vehicles` array; no 500; simulated or MTREC data                                                        | [ ]   |
| 2.3  | `curl -s "http://localhost:8000/api/v1/train/timetable?line=kelana_jaya"`                                                                    | JSON with timetable data (or empty if GTFS not loaded); no 500                                                     | [ ]   |
| 2.4  | `curl -s "http://localhost:8000/api/v1/bus/arrivals?route=641&stop_id=1002655"`                                                              | JSON with `arrivals`, `source`, `available`; no 500                                                                | [ ]   |
| 2.5  | `curl -s "http://localhost:8000/api/v1/bus/live-vehicles?route=641"`                                                                         | JSON with `vehicles`, `source`, `available`; no 500                                                                | [ ]   |
| 2.6  | `curl -s "http://localhost:8000/api/v1/routing/search?q=KLCC"`                                                                               | JSON array of location objects; at least one suggestion                                                            | [ ]   |
| 2.7  | Get `origin` and `dest` from search; then `curl -s "http://localhost:8000/api/v1/routing/route/detailed-transit?origin=...&destination=..."` | JSON with `steps`, `duration_minutes`, `polyline`; no 500                                                          | [ ]   |
| 2.8  | Same origin/dest: `curl -s "http://localhost:8000/api/v1/routing/compare?origin=...&destination=..."`                                        | JSON with `driving`, `transit`, etc.; `transit.duration_minutes` within ±5 min of 2.7                              | [ ]   |
| 2.9  | If GEMINI_API_KEY set: call AI prediction endpoint                                                                                           | JSON with AI insight; no 500                                                                                       | [ ]   |


---

### Part 3: Transit Directions — Full User Journey


| Step | Action                                            | Expected Result                                                                          | Pass? |
| ---- | ------------------------------------------------- | ---------------------------------------------------------------------------------------- | ----- |
| 3.1  | Go to Transit Directions page                     | Page loads; "From" and "To" inputs visible                                               | [ ]   |
| 3.2  | Type "KL" in From field                           | Dropdown appears with suggestions (e.g. KLCC, KL Sentral); **not clipped** by parent     | [ ]   |
| 3.3  | Click a suggestion (e.g. KLCC)                    | From field fills; dropdown closes                                                        | [ ]   |
| 3.4  | Type "Sun" in To field                            | Dropdown appears (e.g. Sunway Pyramid)                                                   | [ ]   |
| 3.5  | Click suggestion                                  | To field fills; dropdown closes                                                          | [ ]   |
| 3.6  | Click Swap button                                 | From and To values swap                                                                  | [ ]   |
| 3.7  | Click Get Directions                              | Loading indicator; route loads with steps; map shows polyline                            | [ ]   |
| 3.8  | Expand a bus step (if route has bus)              | Step expands; shows bus route, stop, ETA if live data                                    | [ ]   |
| 3.9  | Check "Show all trains"                           | Loading bar appears; train icons appear on rail paths; no floating off track             | [ ]   |
| 3.10 | Uncheck "Show all trains"; check "Show all buses" | Loading bar; bus icons on map (or "no buses" if Redis empty)                             | [ ]   |
| 3.11 | Check both "Show all trains" and "Show all buses" | Single loading bar until both done; trains + buses visible                               | [ ]   |
| 3.12 | Hover/click a train icon                          | Popup shows line, train ID; icon is on correct colored track (AGL orange, KJL red, etc.) | [ ]   |
| 3.13 | Hover/click a bus icon (if on route)              | Popup shows "Bus arriving in X min" when ETA available                                   | [ ]   |
| 3.14 | If route has LRT: look for timetable              | Link or timetable section visible                                                        | [ ]   |


---

### Part 4: Map & Rail Path Verification


| Step | Action                                                                      | Expected Result                                                                         | Pass? |
| ---- | --------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- | ----- |
| 4.1  | Get a route that crosses LRT (e.g. KLCC → Sunway); enable "Show all trains" | Colored polylines visible: AGL, KJL, SPL, MRT Kajang, MRT Putrajaya, Monorail           | [ ]   |
| 4.2  | Inspect MRT Kajang polyline                                                 | Path runs Kwasa Damansara → Kajang; no sudden jumps or wrong order                      | [ ]   |
| 4.3  | Inspect MRT Putrajaya polyline                                              | Path runs Kwasa Damansara → Putrajaya Sentral; no jumps                                 | [ ]   |
| 4.4  | Check train icons                                                           | Each icon sits on its line; AGL trains on AGL track; KJL on KJL; no cross-line snapping | [ ]   |
| 4.5  | If MTREC used: check line labels                                            | "KGL" trains appear on MRT Kajang path; "PYL" on MRT Putrajaya                          | [ ]   |


---

### Part 5: Traffic Predictions (Dashboard) — Full User Journey


| Step | Action                                                                  | Expected Result                                                       | Pass? |
| ---- | ----------------------------------------------------------------------- | --------------------------------------------------------------------- | ----- |
| 5.1  | Go to Dashboard                                                         | Page loads; origin/destination inputs visible                         | [ ]   |
| 5.2  | Type "KL" in origin                                                     | Real suggestions from API (not mock "X Downtown")                     | [ ]   |
| 5.3  | Select origin; type in destination; select                              | Both fields filled with real locations                                | [ ]   |
| 5.4  | Click Get Predictions                                                   | Driving and Transit cards appear                                      | [ ]   |
| 5.5  | Note Transit card duration (e.g. 45 min)                                | —                                                                     | [ ]   |
| 5.6  | Go to Transit Directions; enter same origin/destination; Get Directions | Route loads; note total duration                                      | [ ]   |
| 5.7  | Compare                                                                 | Transit card duration ≈ Transit Directions total (±10 min acceptable) | [ ]   |
| 5.8  | On Transit card: click "View Transit Directions" link                   | Navigates to Transit Directions with origin/dest pre-filled           | [ ]   |
| 5.9  | If GEMINI_API_KEY set                                                   | AI badge visible; insight text (e.g. "Gemini suggests...")            | [ ]   |
| 5.10 | Remove GEMINI_API_KEY; restart backend; get predictions again           | Predictions still show; no AI badge; no crash                         | [ ]   |


---

### Part 6: Error Handling & Fallbacks


| Step | Action                                                                                      | Expected Result                                     | Pass? |
| ---- | ------------------------------------------------------------------------------------------- | --------------------------------------------------- | ----- |
| 6.1  | Stop Redis; call `GET /api/v1/bus/arrivals?route=641&stop_id=1002655`                       | `available: false`, `source: "unavailable"`; no 500 | [ ]   |
| 6.2  | With Redis stopped: Transit Directions with bus route; enable "Show all buses"              | Graceful message or empty; no crash                 | [ ]   |
| 6.3  | Invalid origin: `GET /api/v1/routing/route/detailed-transit?origin=invalid&destination=...` | 4xx or empty; no 500                                | [ ]   |
| 6.4  | Open F12 Console; trigger any normal flow                                                   | No red errors; no unhandled promise rejections      | [ ]   |
| 6.5  | Check backend logs during normal flows                                                      | No 500 stack traces for valid requests              | [ ]   |


---

### Part 7: Loading & UX


| Step | Action                                                 | Expected Result                                                          | Pass? |
| ---- | ------------------------------------------------------ | ------------------------------------------------------------------------ | ----- |
| 7.1  | Transit Directions; Get route; check "Show all trains" | "Loading trains…" bar appears; disappears when done                      | [ ]   |
| 7.2  | Check "Show all buses"                                 | "Loading buses…" bar appears; disappears when done                       | [ ]   |
| 7.3  | Check both at once                                     | Single bar "Loading trains and buses…" or similar; stays until both done | [ ]   |
| 7.4  | Open From dropdown; scroll page                        | Dropdown not clipped; remains visible and selectable                     | [ ]   |
| 7.5  | Resize to mobile width                                 | No layout break; dropdown usable                                         | [ ]   |


---

### Part 8: End-to-End Smoke Test (Single Run)

Execute in order; do not proceed if any step fails.


| #   | Step                                                                  | Pass? |
| --- | --------------------------------------------------------------------- | ----- |
| 1   | Start backend + frontend; verify health                               | [ ]   |
| 2   | Transit Directions: "KLCC" → "Sunway Pyramid" → Get Directions        | [ ]   |
| 3   | Enable "Show all trains" → loading bar → train icons on tracks        | [ ]   |
| 4   | Enable "Show all buses" → loading bar → bus icons (or graceful empty) | [ ]   |
| 5   | Dashboard: same OD → Get Predictions                                  | [ ]   |
| 6   | Transit card duration ≈ Transit Directions total                      | [ ]   |
| 7   | "View Transit Directions" link works                                  | [ ]   |
| 8   | If Gemini: AI insight visible                                         | [ ]   |
| 9   | F12 Console: no errors                                                | [ ]   |
| 10  | Backend logs: no 500 for above flows                                  | [ ]   |


---

### Sign-Off

- **All Part 1–7 items passed** (or explicitly documented as N/A)
- **Part 8 smoke test passed** (all 10 steps)
- **No critical console errors** during verification
- **No 500 errors** in backend logs for normal user flows

**Verified by:** _______________ **Date:** _______________