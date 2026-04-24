# How the Real-Time Bus Pipeline Integrates with the Route Map

This describes how the Redis-backed bus pipeline (Phase 1) plugs into the **Route map** on **http://localhost:5173/directions/v2**.

---

## Current flow (without pipeline)

1. User enters origin/destination on `/directions/v2` and clicks Get Directions.
2. Frontend calls the backend (e.g. `GET /api/v1/routing/route/detailed-transit?origin=...&destination=...`). The Vite dev server proxies `/api/v1` to the backend at http://localhost:5000.
3. Backend builds the route and, for each **bus** step, calls `RapidKLRealtimeClient.get_arrival_times(route, stop_id)` (scrapes kiosk, in-memory cache).
4. Backend returns a route JSON that includes `rapidkl_bus_info` on bus steps (e.g. `next_arrival: 3`, `arrivals: [...]`).
5. **RouteResult** renders:
   - Step-by-step list (with "Bus 641 · arrives in 3 min" from `rapidklBusInfo`).
   - **RouteMap** with `stepLabels` like `["Walk 7 min", "Bus 641, 16 min", ...]` (duration only; no "arrives in" on the map).

So today the **map** shows step labels (e.g. "Bus 641, 16 min") but not the live "arrives in 3 min" in the tooltip. The step list below the map does show it.

---

## With Phase 1 (Redis + producer) – how it will work

### Backend (no change to API shape)

- A **producer** process periodically scrapes the kiosk for selected route+stop pairs and writes to **Redis** (e.g. `bus:arrivals:{route}:{stop_id}`).
- When the backend builds a route, it **reads Redis first** for each bus step’s arrival times; on cache miss it falls back to the current kiosk scrape and can backfill Redis.
- The API response is **unchanged**: same `rapidkl_bus_info` (e.g. `next_arrival`, `arrivals`) on bus steps; only the **source** of that data is Redis instead of (or before) the kiosk.

So the **Route map and step list already consume “real-time” data** once the backend uses Redis: no frontend change is required for the map to be “powered” by the pipeline. The map will show the same step labels; the step list will show Redis-backed “arrives in X min”.

### Frontend: show live arrival on the map tooltips (optional but recommended)

Today the map’s step tooltips use `stepLabels` built only from duration (e.g. "Bus 641, 16 min"). To **integrate** live arrival into the **map**:

- In **RouteResult**, when building `stepLabels`, for any step that has `step.transitDetails?.rapidklBusInfo?.next_arrival`, append it to the label, e.g.:
  - `"Bus 641, 16 min"` → `"Bus 641, 16 min · arrives in 3 min"`.
- Pass this enriched `stepLabels` into **RouteMap** (same prop as today). The map’s pin tooltips will then show the same “arrives in X min” as the step list.

So:

- **Backend:** Redis → route response with `rapidkl_bus_info` → same as now.
- **Frontend:** Use `rapidklBusInfo.next_arrival` when building `stepLabels` so the **Route map** tooltips show “arrives in X min” when available.

That is the full integration of the pipeline with the Route map: backend serves Redis-backed data, frontend shows it in both the step list and the map.

---

## Optional: live refresh on the map (later)

If you add an endpoint like `GET /api/v1/bus/arrivals?route=641&stop_id=1002655` that reads from Redis:

- The directions page could **poll** this for each bus step (e.g. every 60s) and update:
  - The step list’s “arrives in X min” block, and
  - The `stepLabels` passed to **RouteMap**, so the map tooltips refresh without the user requesting directions again.

Same Route map component; only the labels (and optionally a “Last updated” hint) change over time.

---

## Summary

| Piece | Role |
|-------|------|
| **Backend (Redis + producer)** | Fills Redis with arrival times; route API reads Redis first and returns same `rapidkl_bus_info` on bus steps. |
| **Route map on /directions/v2** | Receives `stepLabels` from RouteResult. With no change, it already shows Redis-backed data (step list does). |
| **Integration “on the map”** | Build `stepLabels` from `rapidklBusInfo.next_arrival` so map **tooltips** show “Bus 641, 16 min · arrives in 3 min”. |
| **Optional** | Poll a bus arrivals API and update `stepLabels` (and step list) so the map tooltips stay live. |

So the pipeline integrates with the Route map by (1) backend serving Redis-backed arrivals in the existing route response, and (2) frontend using that data in `stepLabels` so the map shows “arrives in X min” in the tooltips.
