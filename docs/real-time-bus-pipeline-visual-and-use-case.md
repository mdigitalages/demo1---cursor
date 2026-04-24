# Real-Time Bus Pipeline: Visual Overview and Use Case

This document shows what the Kafka-style real-time bus pipeline looks like when implemented in TransitNow, and a concrete use case for it.

**Live bus data and WSL:** The producer is designed to run in WSL/Linux (`bash scripts/run_producer.sh`). Backend and API use the same Redis; set `REDIS_HOST` and `REDIS_PORT` so both point to the same instance. If Redis runs in WSL and the backend runs on Windows, either run the backend in WSL too (use `localhost`) or set `REDIS_HOST` to the WSL IP (e.g. from `wsl hostname -I`).

**Ports (Windows):** On Windows, ports 8000 and 8080 may be in an excluded range. The project uses **backend: 5000** and **frontend: 5173**. Start backend with `$env:PORT="5000"; python start_server.py` from `fdemo1`.

---

## 1. What It Looks Like When Implemented

### Phase 1: Redis + Producer (minimal implementation)

Data flows like this:

```mermaid
flowchart TB
  subgraph producer [Background producer]
    Kiosk[RapidKL kiosk]
    Parse[Parse arrival times]
    Kiosk --> Parse
    Parse --> RedisWrite[Write to Redis]
  end

  subgraph api [Your app]
    Redis[(Redis cache)]
    FastAPI[FastAPI route_client]
    Redis --> FastAPI
    FastAPI --> Frontend[React frontend]
  end

  RedisWrite --> Redis

  Frontend --> User[User sees bus arrival times]
```

**What the user actually sees (no UI change):**

- Same **Transit Directions** page: origin, destination, “Get Directions”.
- Same **step-by-step route** with bus segments.
- The difference: **“Bus 641 – arrives in 3 min”** (and similar) comes from **Redis** instead of scraping the kiosk on every request. Responses are faster and more stable under load.

So Phase 1 does not add new screens; it makes the existing “bus arrives in X min” data real-time-style and more reliable.

---

### Phase 1 + optional “Live arrivals” API (same stack, one new endpoint)

If you add something like `GET /api/v1/bus/arrivals?route=641&stop_id=1002655` that reads from Redis:

```mermaid
sequenceDiagram
  participant Producer as Producer (every 1–2 min)
  participant Kiosk as RapidKL kiosk
  participant Redis as Redis
  participant API as FastAPI
  participant User as User / Frontend

  loop Every 1–2 minutes
    Producer->>Kiosk: Scrape arrivals (route+stop)
    Kiosk-->>Producer: HTML
    Producer->>Producer: Parse
    Producer->>Redis: SET bus:arrivals:641:1002655
  end

  User->>API: Get directions (KLCC → Sunway)
  API->>Redis: GET bus:arrivals:641:1002655
  Redis-->>API: [3 min, 12 min, 25 min]
  API->>API: Build route steps with arrival times
  API-->>User: Route with "Bus 641 – 3 min"

  Note over User: Optional: User opens "Live arrivals" widget
  User->>API: GET /api/v1/bus/arrivals?route=641&stop=1002655
  API->>Redis: GET
  Redis-->>API: Same data
  API-->>User: JSON arrivals (e.g. for a small live widget)
```

Again, the main “visual” for the user is the existing Transit Directions screen; the only optional extra is a small **live arrivals** widget (e.g. “Next buses at this stop: 3 min, 12 min”) that polls that new endpoint.

---

### Full pipeline (Phase 2 + Phase 3): Kafka, streaming, and batch

If you add Kafka and later batch (S3 + Spark + Iceberg), the **architecture** looks like this:

```mermaid
flowchart LR
  subgraph ingest [Ingest]
    Kiosk[RapidKL kiosk]
    Producer[Producer]
    Kiosk --> Producer
    Producer --> Kafka[Kafka topic]
  end

  subgraph realtime [Real-time]
    Consumer[Streaming consumer]
    Redis[(Redis)]
    Kafka --> Consumer
    Consumer --> Redis
    API[FastAPI]
    Redis --> API
    API --> FE[Frontend]
  end

  subgraph batch [Batch / history]
    KC[Kafka Connect]
    S3[(S3)]
    Spark[Spark batch]
    Iceberg[(Iceberg)]
    Kafka --> KC
    KC --> S3
    S3 --> Spark
    Spark --> Iceberg
  end

  subgraph analytics [Analytics / predictions]
    Dashboard[Analytics dashboard]
    ML[ML / predictions]
    Iceberg --> Dashboard
    Iceberg --> ML
  end
```

**What the user could see (future use cases):**

| Where | What it looks like |
|-------|---------------------|
| **Transit Directions (today)** | “Bus 641 – arrives in 3 min” (from Redis in Phase 1; from Kafka→Redis in Phase 2). Same UI, better data path. |
| **Live arrivals widget (optional)** | Small panel or modal: “Stop: KLCC – Route 641: 3 min, 12 min, 25 min” (polling `GET /api/v1/bus/arrivals`). |
| **Live bus map (if you get position API later)** | Map with moving bus icons for a route (positions from Redis/Kafka). |
| **Dashboard / analytics (Phase 3)** | “Bus 641 at this stop is typically 2 min late on Tuesdays” or “Peak delay: 10:00–11:00” (from Iceberg/history). |
| **Predictions (Phase 3)** | “Expected arrival: 10:23” using historical patterns + real-time (Iceberg + Redis). |

So: **implemented in the app**, the “visual” is mostly the existing Transit Directions flow plus optional widgets/maps/analytics that consume the same pipeline.

---

## 2. Concrete Use Case: Commuter from KLCC to Sunway

**Persona:** Sarah opens TransitNow on her phone to see how to get from KLCC to Sunway and when the next bus is.

**Without the pipeline (current):**

1. She enters “KLCC” and “Sunway”, clicks Get Directions.
2. For each bus step in the route, the backend scrapes the RapidKL kiosk (e.g. route 641, stop 1002655).
3. If the kiosk is slow or down, the request is slow or parts of the route show “Real-time data not available.”
4. Every new request repeats the same scrapes.

**With Phase 1 (Redis + producer):**

1. A **producer** (separate process) has already been refreshing arrivals for important route+stop pairs every 1–2 minutes and writing them to Redis.
2. Sarah enters “KLCC” and “Sunway”, clicks Get Directions.
3. The backend looks up **Redis** first (e.g. `bus:arrivals:641:1002655`). It gets “3 min, 12 min, 25 min” in a few milliseconds.
4. The response is fast and the steps show **“Bus 641 – arrives in 3 min”** (and similar for other legs) without scraping on her request.
5. If Redis is missing that key (e.g. new route/stop), the backend falls back to the current kiosk scrape and can backfill Redis for next time.

**Result:** Same UI, faster and more reliable “bus arrives in X min” for Sarah. Less load on the kiosk and fewer timeouts.

---

**With Phase 2 (Kafka in the middle):**

- The producer writes to a **Kafka topic** instead of (or in addition to) Redis.
- A **streaming consumer** reads from Kafka and writes to Redis.
- FastAPI still reads from Redis; Sarah’s experience is the same as Phase 1.
- Benefits: you can add more consumers (e.g. one for analytics, one for alerts) and replay events.

---

**With Phase 3 (batch + Iceberg):**

- Events are also stored in **S3** (e.g. via Kafka Connect), then processed into **Parquet/Iceberg** by batch jobs.
- TransitNow (or an internal dashboard) can query **historical** data: e.g. “Bus 641 at stop 1002655 on Tuesday mornings is on average 2 minutes late.”
- You could show Sarah: “Based on past weeks, expect ~2 min delay at this stop” or use history to improve ETA predictions.

**Use case in one line:**  
*“When a commuter gets transit directions, they see up-to-date ‘bus in X min’ from Redis (Phase 1); the same pipeline can later power live widgets, maps, and historical analytics (Phases 2–3) without changing the core UX.”*

---

## 3. Summary Table

| Phase | What’s implemented | What the user sees |
|-------|--------------------|---------------------|
| **Phase 1** | Producer (kiosk → Redis) + FastAPI reads Redis first | Same Transit Directions; “Bus 641 – 3 min” is faster and more reliable. Optional: small “live arrivals” widget. |
| **Phase 2** | Kafka + streaming consumer → Redis | Same as Phase 1; pipeline is more scalable and replayable. |
| **Phase 3** | S3 + Spark + Iceberg (batch) | Same real-time UX plus analytics/predictions (e.g. “typically 2 min late”, or improved ETAs from history). |

The “visual” is: **your existing Transit Directions and (optionally) a small live arrivals or analytics view**—all fed by the same real-time (and optionally batch) pipeline described in the plan.
