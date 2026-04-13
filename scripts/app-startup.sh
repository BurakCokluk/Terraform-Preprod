#!/bin/bash
set -e

# Log all output
exec > >(tee -i /var/log/app-startup.log)
exec 2>&1

echo "[$(date)] Starting FastAPI app startup script..."

# Update system
apt-get update
apt-get install -y python3.10 python3-pip python3-venv curl

# Create application directory
mkdir -p /opt/app
cd /opt/app

# Create Python virtual environment
python3 -m venv venv
source venv/bin/activate

# Install dependencies
pip install --upgrade pip setuptools wheel
pip install fastapi uvicorn prometheus-client

# Create FastAPI application
cat > app.py << PYEOF
import random
import time
import asyncio
from contextlib import asynccontextmanager
from datetime import datetime

from fastapi import FastAPI, Request
from prometheus_client import Counter, Histogram, generate_latest
from uvicorn import Config, Server

# Prometheus metrics
REQUEST_COUNT = Counter(
    'app_requests_total',
    'Total number of requests',
    ['method', 'endpoint', 'status']
)
REQUEST_DURATION = Histogram(
    'app_request_duration_seconds',
    'Request duration in seconds',
    ['method', 'endpoint']
)
ERROR_COUNT = Counter(
    'app_errors_total',
    'Total number of errors',
    ['error_type']
)

@asynccontextmanager
async def lifespan(app: FastAPI):
    # Startup
    print(f"[{datetime.now()}] FastAPI app starting...")
    yield
    # Shutdown
    print(f"[{datetime.now()}] FastAPI app shutting down...")

app = FastAPI(title="PreProd Demo API", version="1.0.0", lifespan=lifespan)

@app.middleware("http")
async def metrics_middleware(request: Request, call_next):
    start_time = time.time()
    try:
        response = await call_next(request)
        duration = time.time() - start_time
        REQUEST_DURATION.labels(
            method=request.method,
            endpoint=request.url.path
        ).observe(duration)
        REQUEST_COUNT.labels(
            method=request.method,
            endpoint=request.url.path,
            status=response.status_code
        ).inc()
        return response
    except Exception as e:
        ERROR_COUNT.labels(error_type=type(e).__name__).inc()
        raise

@app.get("/")
async def root():
    return {
        "message": "Welcome to PreProd FastAPI Demo",
        "endpoints": {
            "health": "/health",
            "status": "/status",
            "data": "/data",
            "metrics": "/metrics"
        }
    }

@app.get("/health")
async def health():
    return {"status": "healthy"}

@app.get("/status")
async def status():
    return {
        "status": "running",
        "timestamp": datetime.now().isoformat(),
        "version": "1.0.0"
    }

@app.get("/data")
async def get_data():
    """Endpoint that randomly simulates delays and errors for testing."""
    # 20% chance of delay (2-5 seconds)
    if random.random() < 0.2:
        delay = random.uniform(2, 5)
        print(f"[{datetime.now()}] Simulating delay of {delay:.2f}s")
        await asyncio.sleep(delay)
    
    # 5% chance of 500 error
    if random.random() < 0.05:
        print(f"[{datetime.now()}] Simulating 500 error")
        ERROR_COUNT.labels(error_type="simulated_error").inc()
        return {"error": "Simulated server error"},  500
    
    return {
        "data": {
            "message": "Sample data from FastAPI",
            "timestamp": datetime.now().isoformat(),
            "metrics_available": "/metrics"
        }
    }

@app.get("/metrics")
async def metrics():
    """Prometheus metrics endpoint."""
    return generate_latest()

if __name__ == "__main__":
    print(f"[{datetime.now()}] Starting Uvicorn server...")
    config = Config(
        app=app,
        host="0.0.0.0",
        port=8000,
        log_level="info"
    )
    server = Server(config)
    asyncio.run(server.serve())
PYEOF

# Create systemd service file for the app
cat > /etc/systemd/system/fastapi-app.service << EOF
[Unit]
Description=FastAPI PreProd Application
After=network.target

[Service]
Type=simple
WorkingDirectory=/opt/app
Environment="PATH=/opt/app/venv/bin"
ExecStart=/opt/app/venv/bin/python app.py
Restart=on-failure
RestartSec=10
User=ubuntu
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Start the app service
systemctl daemon-reload
systemctl enable fastapi-app.service
systemctl start fastapi-app.service

# Wait for app to start
sleep 5

# Start background traffic generator loop
nohup bash << BASHEOF > /var/log/traffic-generator.log 2>&1 &
#!/bin/bash
echo "[$(date)] Starting traffic generator..."
while true; do
    for endpoint in / /status /data /metrics; do
        curl -s http://localhost:8000$endpoint > /dev/null 2>&1 &
    done
    sleep 5
done
BASHEOF

echo "[$(date)] FastAPI app startup script completed!"
