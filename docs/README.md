# Pipeline and integration docs

This folder documents the **live bus pipeline** (Redis/WSL, producer, API) and how it integrates with the route map.

**Setting up the project from scratch** (venv, `npm install`, ports, `Run-TransitNow.bat`): see the repository root **[README.md](../README.md)**.

## Quick reference: URLs and ports

| Service | URL | Port |
|---------|-----|------|
| **Backend API** | http://localhost:5000 | 5000 |
| **Frontend (Vite)** | http://localhost:5173 | 5173 |
| **Route map** | http://localhost:5173/directions/v2 | — |

> **Note:** On Windows, ports 8000 and 8080 may be in an excluded range (7987–8086). The project uses **5000** (backend) and **5173** (frontend) instead. The Vite proxy forwards `/api/v1` to `http://localhost:5000`.

## Documents

- **live-bus-sources.md** – Where live data comes from: kiosk ETA scrape, kiosk Socket.IO AVL (GPS), and [Malaysia Transit MCP](https://github.com/hithereiamaliff/mcp-malaysiatransit); how to run the Socket.IO connector so the route map shows real bus positions like the RapidKL kiosk.

- **[real-time-bus-pipeline-visual-and-use-case.md](real-time-bus-pipeline-visual-and-use-case.md)** – Real-time bus data pipeline: architecture, visual overview, and use case.
- **[realtime-pipeline-route-map-integration.md](realtime-pipeline-route-map-integration.md)** – How the pipeline integrates with the route map and directions UI.
- **[verification-checklist.md](verification-checklist.md)** – Full verification checklist before deployment.
