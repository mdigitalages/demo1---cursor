# Live Bus Data Sources for the Route Map

This doc describes how we get **live bus data** (ETAs and/or GPS positions) and how the [Malaysia Transit MCP](https://github.com/hithereiamaliff/mcp-malaysiatransit) can help.

**App URLs:** Backend API at http://localhost:5000 | Frontend at http://localhost:5173 | Route map at http://localhost:5173/directions/v2

---

## 1. What We Have Today

| Source | Data | How |
|--------|------|-----|
| **RapidKL Kiosk (HTTPS)** | **Arrival times (ETA)** per stop | Backend scrapes [myrapidbus.prasarana.com.my/kiosk](https://myrapidbus.prasarana.com.my/kiosk) (HTML/JS) via `rapidkl_realtime.py`; producer fills Redis; API returns `rapidkl_bus_info` with `arrivals` / `next_arrival` (minutes). |
| **Route map** | Bus icons **along the segment** | Frontend places buses by ETA (e.g. “3 min” → ~80% along path). No real GPS. |
| **Kiosk map** | **Live bus positions (GPS)** | Kiosk uses **Socket.IO** to `rapidbus-socketio-avl.prasarana.com.my`; receives gzip+base64 payload with `bus_no`, `latitude`, `longitude`, `route`; draws markers on Leaflet. We do **not** use this stream yet in our app. |

So today we have **ETA-based** bus positions on our route map; the kiosk has **real GPS** from the same ecosystem.

---

## 2. Kiosk Socket.IO (Prasarana AVL)

The kiosk’s live bus layer comes from:

- **URL:** `https://rapidbus-socketio-avl.prasarana.com.my`
- **Client:** Socket.IO (e.g. `io.connect(url, { transports: ['websocket'] })`)
- **Emit:** `onFts-reload` with `{ sid, uid, provider, route }` (e.g. `provider: 'RKL'`, `route: '641'` or empty for all).
- **Receive:** `onFts-client` with payload that is **base64(gzip(json))**.
- **Content:** JSON keyed by bus id; each value has `bus_no`, `latitude`, `longitude`, `route`, `trip_rev_kind`, etc.

To get the **same** live buses on our route map we can:

1. Run a **backend process** (Node or Python) that connects to this Socket.IO server, subscribes by provider/route, decodes the payload, and writes to Redis (e.g. `bus:live_vehicles:{route}`).
2. Expose **GET /api/v1/bus/live-vehicles?route=641** that reads from Redis and returns `{ vehicles: [ { lat, lng, bus_no, route } ] }`.
3. On the **frontend**, for each bus route in the current journey, call that API and overlay the returned positions as bus icons on the route map (like the kiosk does).

We **cannot** “scrape” the browser tab from our server (cross-origin, no access to the tab’s JS state). We **can** talk to the same Socket.IO server from our own process and then serve that data to our map.

---

## 3. Malaysia Transit MCP / Middleware

The [mcp-malaysiatransit](https://github.com/hithereiamaliff/mcp-malaysiatransit) repo is an **MCP server** that calls a **Malaysia Transit Middleware API** (default: `https://malaysiatransit.techmavie.digital`). It offers:

- **`get_live_vehicles`** – live bus/train positions by area (e.g. `klang-valley`) and optional type (`bus` / `rail`).
- **`get_stop_arrivals`** – real-time arrival predictions at a stop (shape-based, 40–60% more accurate).
- **Service areas:** Klang Valley (Rapid Rail KL, Rapid Bus KL, MRT Feeder), Penang, Ipoh, Seremban, etc.

So for **Klang Valley** we could:

- Call the **middleware HTTP API** (if documented or discoverable) from our backend to get `get_live_vehicles(area: "klang-valley", type: "bus")` and optionally `get_stop_arrivals` for our stops.
- Use that to either (a) replace our kiosk ETA scrape with middleware arrivals, or (b) add **live GPS** from the middleware to our route map (same idea as the Socket.IO path: backend fetches → Redis or direct response → frontend overlays on map).

The MCP itself is for **AI assistants** (Claude, Cursor, etc.); our **backend** would talk to the **same middleware** over HTTP if the API is public. The repo doesn’t list the exact REST endpoints; you’d need to inspect the MCP code or ask the maintainers for the middleware API spec.

---

## 4. Summary: Putting Live Buses on the Route Map

| Approach | Pros | Cons |
|----------|------|------|
| **Keep current (ETA only)** | Already works; no new infra | No real GPS; buses are estimated along the segment. |
| **Prasarana Socket.IO** | Same feed as kiosk; real GPS; we control the process | Need a small connector (Node/Python) and Redis (or similar) to store by route. |
| **Malaysia Transit Middleware** | Multi-city; may include better ETAs and live vehicles | Need middleware API URL and docs; may require API key or terms. |

Recommended path for **Klang Valley** and “buses like the kiosk”:

1. Add **Redis key** `bus:live_vehicles:{route}` and **GET /api/v1/bus/live-vehicles?route=...** that returns vehicles with `lat`, `lng`, `bus_no`, `route`.
2. Add a **Socket.IO connector** (script or service) that connects to `rapidbus-socketio-avl.prasarana.com.my`, decodes `onFts-client`, and writes into Redis by route.
3. **Frontend:** When showing a route with bus legs, request live vehicles for each route and draw them as bus icons at `(lat, lng)` on the map (in addition to or instead of ETA-based icons when available).

If you later get access to the **Malaysia Transit Middleware** HTTP API, you can add a second source (e.g. `MalaysiaTransitClient`) that fills the same Redis shape or response format so the frontend keeps a single contract: “live vehicles per route.”

---

## 5. Project Data We Already Use

- **`fdemo1/src/ingestion/rapidkl_realtime.py`** – Scrapes kiosk HTML for **ETA** (minutes per stop).
- **`fdemo1/scripts/bus_arrival_producer.py`** – Fetches ETA per (route, stop) and writes to Redis (`bus:arrivals:{route}:{stop_id}`).
- **`fdemo1/src/cache/redis_client.py`** – Reads/writes arrivals; can be extended for live vehicles.
- **`MyRapid - Bus Kiosk.html`** – Reference for kiosk UI and Socket.IO event names/payload format (gzip+base64, `onFts-reload` / `onFts-client`).
- **`tidy-up/src/components/transit/RouteMap.tsx`** – Draws bus icons along the route (ETA-based); can be extended to accept a `liveVehicles` prop for GPS positions.

No other project folders are required for the above; the kiosk HTML is only used as reference, not loaded at runtime.
