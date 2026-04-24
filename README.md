# TransitNow

Transit journey planner for Kuala Lumpur: plan your trip, get step-by-step directions, and see live bus positions and arrival times on the map.

## Repository layout

| Directory | Description |
|-----------|-------------|
| **fdemo1** | Backend (FastAPI): routing API, bus arrivals, live vehicle positions (Redis), Socket.IO connector. See [fdemo1/README.md](fdemo1/README.md). |
| **tidy-up** | Frontend (React + Vite): Plan Your Journey, route map, live bus icons and ETA. See [tidy-up/README.md](tidy-up/README.md). |
| **docs** | Pipeline and integration docs (live bus sources, route map, [verification checklist](docs/verification-checklist.md)). See [docs/README.md](docs/README.md). |

---

## Set everything up again (from scratch)

Use this after you **clone** the repo, copy it to a new machine, or delete **`fdemo1/venv`**, **`tidy-up/node_modules`**, or Python **`__pycache__`** folders.

### Prerequisites

- **Python 3.11+** and **pip** — check with `python --version`
- **Node.js 18+** and **npm** — check with `node -v` and `npm -v`
- **(Optional — live bus map / ETAs)** **Redis** on port **6379** (local install, WSL, or Docker — see [fdemo1/README.md](fdemo1/README.md))

### Ports (read this once)

| Service | Development URL | Notes |
|---------|-------------------|--------|
| **Frontend (Vite)** | http://localhost:5173 | Open this in the browser. |
| **Backend API** | http://localhost:5000 | The **`tidy-up`** dev server proxies `/api/v1` here. Start the backend with **`PORT=5000`** (commands below). |
| **API docs** | http://localhost:5000/docs | Swagger UI when the backend is on 5000. |

The backend’s **default** port if you omit `PORT` is **8000**. That does **not** match the Vite proxy in `tidy-up/vite.config.ts` (it targets **5000** because some Windows builds reserve ports around 8080). For day-to-day dev with **`npm run dev`**, always use **`PORT=5000`**.

### Option A — Windows: one double-click

1. Ensure **`fdemo1/.env`** exists (copy from a backup or create keys as in [Configuration](fdemo1/README.md#configuration)). Keys are optional for basic routing fallbacks.
2. From the **repository root**, double-click **`Run-TransitNow.bat`**.

   It will:

   - Create **`fdemo1\venv`** and run **`pip install -r requirements.txt`** if needed  
   - Run **`npm install`** in **`tidy-up`** if **`node_modules`** is missing  
   - Open separate windows for the **live bus pipeline** (same idea as `run_live_vehicles.sh`), the **API** on port **5000**, and **`npm run dev`**

   **Optional environment variables** (set in **cmd** before running the bat, or use a shortcut that sets them):

   | Variable | Effect |
   |----------|--------|
   | `START_REDIS=1` | Runs `docker compose up -d redis` from **`fdemo1`** (needs Docker). |
   | `SKIP_LIVE_BUS=1` | Skips producer + Socket.IO windows; only API + frontend. |
   | `SKIP_PRODUCER=1` | Passed through: only the live-vehicles script, not the arrival producer. |

3. Open **http://localhost:5173**.

### Option B — Manual setup (Windows, macOS, Linux)

**1. Backend — virtualenv and dependencies**

```bash
cd fdemo1
python -m venv venv
```

Activate the venv:

- **Windows (PowerShell):** `.\venv\Scripts\Activate.ps1`
- **Windows (cmd):** `venv\Scripts\activate.bat`
- **macOS / Linux:** `source venv/bin/activate`

```bash
pip install -r requirements.txt
```

**2. Backend — start the API on port 5000 (matches Vite)**

PowerShell (from `fdemo1`):

```powershell
$env:PORT = "5000"
python start_server.py
```

cmd (from `fdemo1`):

```bat
set PORT=5000
python start_server.py
```

macOS / Linux (from `fdemo1`):

```bash
PORT=5000 python start_server.py
```

**3. Frontend**

In a **second** terminal:

```bash
cd tidy-up
npm install
npm run dev
```

Open **http://localhost:5173**.

**4. (Optional) Live bus positions and stop ETAs**

1. Start **Redis** (e.g. from `fdemo1`: `docker compose up -d redis` if you use Docker).  
2. With the **`fdemo1`** venv active and **`PYTHONPATH`** including `src` (the shell scripts set this), run:

   - **Linux / macOS / WSL / Git Bash:** `bash scripts/run_live_vehicles.sh`  
   - **Windows:** `fdemo1\scripts\run_live_vehicles.bat`

See [fdemo1/README.md](fdemo1/README.md) for Redis/WSL, Kafka, and production.

---

## Verification

Before deployment or marking the project complete:

- **Full checklist:** [docs/verification-checklist.md](docs/verification-checklist.md)

**Quick smoke test (~5 min):**

1. Backend on **5000** + frontend **`npm run dev`**  
2. Transit Directions: e.g. KLCC → Sunway Pyramid → Get Directions  
3. Optional: “Show all trains” / “Show all buses” if you have the right APIs and Redis  
4. Browser console: no red errors; backend: no HTTP 500 on your actions  

---

**TransitNow** — Transit planning in Kuala Lumpur with live bus data.
