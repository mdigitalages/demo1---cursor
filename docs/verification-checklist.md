# Full Verification Checklist

Run this full verification before marking the project complete or deploying. Each section has explicit steps, expected results, and pass/fail criteria. **Do not skip steps.**

**Ports:** Backend: 5000 | Frontend (Vite): 5173. On Windows, 8000/8080 may be excluded; the project uses 5000/5173.

---

## Part 1: Prerequisites & Environment

| Step | Action | Expected Result | Pass? |
|------|--------|-----------------|-------|
| 1.1 | From `fdemo1`: `$env:PORT="5000"; python start_server.py` (or `python -m uvicorn src.api.main:app --host 127.0.0.1 --port 5000`) | Server starts; no traceback; "Uvicorn running" | [ ] |
| 1.2 | `curl -s http://localhost:5000/health` | `{"status":"healthy",...}`; HTTP 200 | [ ] |
| 1.3 | `cd tidy-up && npm run dev` (or `npm run build`) | Frontend starts; no build errors | [ ] |
| 1.4 | Open `http://localhost:5173` (or built port) | App loads; no blank screen; no console errors (F12) | [ ] |
| 1.5 | Check `.env` in fdemo1 | `GOOGLE_MAPS_API_KEY` present; optional `GEMINI_API_KEY`, `MTREC_TRAIN_API_URL` | [ ] |
| 1.6 | If using bus live data: `redis-cli ping` | `PONG` | [ ] |

---

## Part 2: Backend API Verification (curl/Postman)

| Step | Command | Expected Response | Pass? |
|------|---------|-------------------|-------|
| 2.1 | `curl -s http://localhost:5000/api/v1/train/rail-paths` | JSON with keys: `agl`, `kjl`, `spl`, `mrt kajang`, `mrt putrajaya`, `monorail` | [ ] |
| 2.2 | `curl -s http://localhost:5000/api/v1/train/live-vehicles` | JSON with `vehicles` array; no 500 | [ ] |
| 2.3 | `curl -s "http://localhost:5000/api/v1/train/timetable?line=kelana_jaya"` | JSON with timetable data (or empty if GTFS not loaded); no 500 | [ ] |
| 2.4 | `curl -s "http://localhost:5000/api/v1/bus/arrivals?route=641&stop_id=1002655"` | JSON with `arrivals`, `source`, `available`; no 500 | [ ] |
| 2.5 | `curl -s "http://localhost:5000/api/v1/bus/live-vehicles?route=641"` | JSON with `vehicles`, `source`, `available`; no 500 | [ ] |
| 2.6 | `curl -s "http://localhost:5000/api/v1/routing/search?q=KLCC"` | JSON array of location objects; at least one suggestion | [ ] |
| 2.7 | Get `origin` and `dest` from search; call `detailed-transit` | JSON with `steps`, `duration_minutes`, `polyline`; no 500 | [ ] |
| 2.8 | Same origin/dest: call `compare` | `transit.duration_minutes` within ±5 min of 2.7 | [ ] |
| 2.9 | If GEMINI_API_KEY set: call AI prediction endpoint | JSON with AI insight; no 500 | [ ] |

---

## Part 3: Transit Directions — Full User Journey

| Step | Action | Expected Result | Pass? |
|------|--------|-----------------|-------|
| 3.1 | Go to Transit Directions page | Page loads; "From" and "To" inputs visible | [ ] |
| 3.2 | Type "KL" in From field | Dropdown appears with suggestions; **not clipped** | [ ] |
| 3.3 | Click a suggestion (e.g. KLCC) | From field fills; dropdown closes | [ ] |
| 3.4 | Type "Sun" in To field | Dropdown appears (e.g. Sunway Pyramid) | [ ] |
| 3.5 | Click suggestion | To field fills; dropdown closes | [ ] |
| 3.6 | Click Swap button | From and To values swap | [ ] |
| 3.7 | Click Get Directions | Loading indicator; route loads with steps; map shows polyline | [ ] |
| 3.8 | Expand a bus step (if route has bus) | Step expands; shows bus route, stop, ETA if live data | [ ] |
| 3.9 | Check "Show all trains" | Loading bar; train icons on rail paths; no floating off track | [ ] |
| 3.10 | Uncheck trains; check "Show all buses" | Loading bar; bus icons on map (or "no buses" if Redis empty) | [ ] |
| 3.11 | Check both trains and buses | Single loading bar until both done | [ ] |
| 3.12 | Hover/click a train icon | Popup shows line, train ID; icon on correct track | [ ] |
| 3.13 | Hover/click a bus icon (if on route) | Popup shows "Bus arriving in X min" when ETA available | [ ] |
| 3.14 | If route has LRT: look for timetable | Link or timetable section visible | [ ] |

---

## Part 4: Map & Rail Path Verification

| Step | Action | Expected Result | Pass? |
|------|--------|-----------------|-------|
| 4.1 | Get route KLCC → Sunway; enable "Show all trains" | Colored polylines: AGL, KJL, SPL, MRT Kajang, MRT Putrajaya, Monorail | [ ] |
| 4.2 | Inspect MRT Kajang polyline | Path runs Kwasa Damansara → Kajang; no jumps | [ ] |
| 4.3 | Inspect MRT Putrajaya polyline | Path runs Kwasa Damansara → Putrajaya Sentral; no jumps | [ ] |
| 4.4 | Check train icons | Each icon on its line; no cross-line snapping | [ ] |
| 4.5 | If MTREC used | "KGL" on MRT Kajang; "PYL" on MRT Putrajaya | [ ] |

---

## Part 5: Traffic Predictions (Dashboard)

| Step | Action | Expected Result | Pass? |
|------|--------|-----------------|-------|
| 5.1 | Go to Dashboard | Page loads; origin/destination inputs visible | [ ] |
| 5.2 | Type "KL" in origin | Real suggestions from API | [ ] |
| 5.3 | Select origin; type destination; select | Both fields filled with real locations | [ ] |
| 5.4 | Click Get Predictions | Driving and Transit cards appear | [ ] |
| 5.5 | Note Transit card duration | — | [ ] |
| 5.6 | Transit Directions: same OD; Get Directions | Route loads; note total duration | [ ] |
| 5.7 | Compare | Transit card ≈ Transit Directions total (±10 min) | [ ] |
| 5.8 | Click "View Transit Directions" on Transit card | Navigates with origin/dest pre-filled | [ ] |
| 5.9 | If GEMINI_API_KEY set | AI badge and insight text visible | [ ] |
| 5.10 | Remove GEMINI_API_KEY; restart; get predictions | Predictions still show; no AI badge; no crash | [ ] |

---

## Part 6: Error Handling & Fallbacks

| Step | Action | Expected Result | Pass? |
|------|--------|-----------------|-------|
| 6.1 | Stop Redis; call bus arrivals API | `available: false`, `source: "unavailable"`; no 500 | [ ] |
| 6.2 | Redis stopped: Transit Directions; enable "Show all buses" | Graceful message or empty; no crash | [ ] |
| 6.3 | Invalid origin: call detailed-transit | 4xx or empty; no 500 | [ ] |
| 6.4 | F12 Console; trigger normal flow | No red errors; no unhandled rejections | [ ] |
| 6.5 | Backend logs during normal flows | No 500 stack traces | [ ] |

---

## Part 7: Loading & UX

| Step | Action | Expected Result | Pass? |
|------|--------|-----------------|-------|
| 7.1 | Get route; check "Show all trains" | "Loading trains…" bar; disappears when done | [ ] |
| 7.2 | Check "Show all buses" | "Loading buses…" bar; disappears when done | [ ] |
| 7.3 | Check both at once | Single bar until both done | [ ] |
| 7.4 | Open From dropdown; scroll page | Dropdown not clipped | [ ] |
| 7.5 | Resize to mobile width | No layout break; dropdown usable | [ ] |

---

## Part 8: End-to-End Smoke Test (Single Run)

Execute in order; do not proceed if any step fails.

| # | Step | Pass? |
|---|------|-------|
| 1 | Start backend + frontend; verify health | [ ] |
| 2 | Transit Directions: "KLCC" → "Sunway Pyramid" → Get Directions | [ ] |
| 3 | Enable "Show all trains" → loading bar → train icons on tracks | [ ] |
| 4 | Enable "Show all buses" → loading bar → bus icons (or graceful empty) | [ ] |
| 5 | Dashboard: same OD → Get Predictions | [ ] |
| 6 | Transit card duration ≈ Transit Directions total | [ ] |
| 7 | "View Transit Directions" link works | [ ] |
| 8 | If Gemini: AI insight visible | [ ] |
| 9 | F12 Console: no errors | [ ] |
| 10 | Backend logs: no 500 for above flows | [ ] |

---

## Sign-Off

- [ ] **All Part 1–7 items passed** (or explicitly documented as N/A)
- [ ] **Part 8 smoke test passed** (all 10 steps)
- [ ] **No critical console errors** during verification
- [ ] **No 500 errors** in backend logs for normal user flows

**Verified by:** _______________ **Date:** _______________
