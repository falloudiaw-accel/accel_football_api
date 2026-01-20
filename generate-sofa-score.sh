#!/usr/bin/env bash
set -euo pipefail

# ==========================================================
# Generator: SofaScore REST API (FastAPI + Postgres + Redis)
# - Uses: sofascore-wrapper (async) SofascoreAPI / Search / Player / Team / Match
# - Adds: Redis cache + rate limiting + optional admin sync endpoints
# - Docker: installs Playwright + Chromium
#
# Usage:
#   ./generate-sofascore-fastapi.sh --name football-api --python 3.12 --force
# ==========================================================

PROJECT_NAME="football-api"
PYTHON_VERSION="3.11"
FORCE="false"
DOCKER_CHECK="true"
WITH_NGINX="false"
WITH_SYNC="false"
WITH_LINT="false"

usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  --name <project_name>     Project folder name (default: football-api)
  --python <version>        Python version for Dockerfile (default: 3.11)
  --force                   Remove project folder if it already exists
  --no-docker-check         Skip Docker/Docker Compose installation checks
  --with-nginx              Add Nginx reverse proxy
  --with-sync               Add admin sync endpoints (protected by X-API-KEY)
  --with-lint               Add black/ruff + Makefile targets
  -h, --help                Show help

Examples:
  $0 --name football-api --force
  $0 --name football-api --python 3.12 --force --with-nginx --with-sync --with-lint
EOF
}

log() { echo "✅ $*"; }
warn() { echo "⚠️  $*"; }
err() { echo "❌ $*" >&2; }

check_cmd() { command -v "$1" >/dev/null 2>&1; }

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --name) PROJECT_NAME="${2:-}"; shift 2 ;;
      --python) PYTHON_VERSION="${2:-}"; shift 2 ;;
      --force) FORCE="true"; shift ;;
      --no-docker-check) DOCKER_CHECK="false"; shift ;;
      --with-nginx) WITH_NGINX="true"; shift ;;
      --with-sync) WITH_SYNC="true"; shift ;;
      --with-lint) WITH_LINT="true"; shift ;;
      -h|--help) usage; exit 0 ;;
      *) err "Argument inconnu: $1"; usage; exit 1 ;;
    esac
  done
  [[ -n "$PROJECT_NAME" ]] || { err "--name est vide."; exit 1; }
  [[ -n "$PYTHON_VERSION" ]] || { err "--python est vide."; exit 1; }
}

check_docker() {
  [[ "$DOCKER_CHECK" == "true" ]] || { warn "Docker check ignoré (--no-docker-check)."; return 0; }
  check_cmd docker || { err "Docker n'est pas installé (commande 'docker' introuvable)."; exit 1; }

  if docker compose version >/dev/null 2>&1; then
    log "Docker OK + Docker Compose OK (docker compose)"
    return 0
  fi
  if check_cmd docker-compose && docker-compose version >/dev/null 2>&1; then
    log "Docker OK + Docker Compose OK (docker-compose)"
    return 0
  fi
  err "Docker Compose n'est pas installé (ni 'docker compose', ni 'docker-compose')."
  exit 1
}

prepare_project_dir() {
  if [[ -d "$PROJECT_NAME" ]]; then
    if [[ "$FORCE" == "true" ]]; then
      warn "Le dossier '$PROJECT_NAME' existe : suppression (--force)."
      rm -rf "$PROJECT_NAME"
    else
      err "Le dossier '$PROJECT_NAME' existe déjà. Utilise --force pour écraser."
      exit 1
    fi
  fi
  mkdir -p "$PROJECT_NAME"
  cd "$PROJECT_NAME"
  log "Dossier projet prêt: $(pwd)"
}

create_structure() {
  mkdir -p app/{api,core,db,services,schemas} tests docker
  log "Structure créée."
}

write_gitignore() {
  cat > .gitignore <<'EOF'
__pycache__/
*.py[cod]
.pytest_cache/
.mypy_cache/
.ruff_cache/
.coverage
htmlcov/
*.log
logs/

.venv/
venv/
env/
ENV/

.env
.env.*
!.env.example

.vscode/
.idea/
.DS_Store
Thumbs.db

postgres_data/
EOF
}

write_env_example() {
  cat > .env <<'EOF'
APP_PORT=8000

DATABASE_URL=postgresql+asyncpg://football_user:password@postgres:5432/football_db
REDIS_URL=redis://redis:6379/0

# Cache TTL (seconds) for SofaScore responses
SOFA_CACHE_TTL=300

# Rate limiting
RATE_LIMIT_PER_MINUTE=60

# Optional admin endpoints
ADMIN_API_KEY=change-this-key
EOF
}

write_requirements() {
  cat > requirements.txt <<'EOF'
fastapi==0.115.6
uvicorn[standard]==0.34.0

# async db
SQLAlchemy==2.0.36
asyncpg==0.30.0

# redis async
redis==5.2.1

# settings
pydantic==2.10.4
pydantic-settings==2.7.0

# HTTP utils
orjson==3.10.12

# sofascore wrapper (async) + playwright dependency
sofascore-wrapper==1.1.1
playwright==1.50.0

# tests
pytest==8.3.4
pytest-asyncio==0.25.2
httpx==0.28.1
EOF

  if [[ "$WITH_LINT" == "true" ]]; then
    cat >> requirements.txt <<'EOF'

ruff==0.8.4
black==24.10.0
EOF
  fi
}

write_makefile() {
  cat > Makefile <<'EOF'
.PHONY: up down logs sh test fmt lint

up:
	docker compose up --build

down:
	docker compose down -v

logs:
	docker compose logs -f --tail=200

sh:
	docker compose run --rm api sh

test:
	docker compose run --rm api pytest -q

fmt:
	docker compose run --rm api sh -c "python -m black . || true"

lint:
	docker compose run --rm api sh -c "python -m ruff check . || true"
EOF
}

write_app_core() {
  cat > app/core/settings.py <<'EOF'
from pydantic_settings import BaseSettings

class Settings(BaseSettings):
    app_port: int = 8000
    database_url: str = "postgresql+asyncpg://football_user:password@localhost:5432/football_db"
    redis_url: str = "redis://localhost:6379/0"
    sofa_cache_ttl: int = 300
    rate_limit_per_minute: int = 60
    admin_api_key: str = "change-this-key"

    class Config:
        env_file = ".env"
        extra = "ignore"

settings = Settings()
EOF

  cat > app/core/rate_limit.py <<'EOF'
import time
from fastapi import Request, HTTPException
from redis.asyncio import Redis
from app.core.settings import settings

# Simple Redis token bucket-ish limiter (per IP per minute)
# Key: rl:<ip>:<epoch_minute> -> increment count
async def rate_limit(request: Request, redis: Redis):
    ip = request.client.host if request.client else "unknown"
    minute = int(time.time() // 60)
    key = f"rl:{ip}:{minute}"
    count = await redis.incr(key)
    if count == 1:
        await redis.expire(key, 70)
    if count > settings.rate_limit_per_minute:
        raise HTTPException(status_code=429, detail="rate limit exceeded")
EOF

  cat > app/db/session.py <<'EOF'
from sqlalchemy.ext.asyncio import create_async_engine, async_sessionmaker, AsyncSession
from app.core.settings import settings

engine = create_async_engine(settings.database_url, pool_pre_ping=True)
SessionLocal = async_sessionmaker(engine, expire_on_commit=False, class_=AsyncSession)
EOF

  cat > app/db/models.py <<'EOF'
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column
from sqlalchemy import String, Integer
from sqlalchemy.dialects.postgresql import JSONB

class Base(DeclarativeBase):
    pass

# We store raw payload as JSONB for flexibility
class Entity(Base):
    __tablename__ = "entities"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    kind: Mapped[str] = mapped_column(String(20), index=True)  # player|team|match|search
    external_id: Mapped[str] = mapped_column(String(50), index=True)  # sofascore id or query
    payload: Mapped[dict] = mapped_column(JSONB)
EOF

  cat > app/db/init_db.py <<'EOF'
from app.db.session import engine
from app.db.models import Base

async def init_db():
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
EOF
}

write_sofa_service() {
  cat > app/services/sofa_client.py <<'EOF'
from contextlib import asynccontextmanager
from sofascore_wrapper.api import SofascoreAPI

# One shared client for the whole app (expensive browser setup)
class SofaClient:
    def __init__(self):
        self.api: SofascoreAPI | None = None

    async def start(self):
        if self.api is None:
            self.api = SofascoreAPI()

    async def stop(self):
        if self.api is not None:
            await self.api.close()
            self.api = None

sofa_client = SofaClient()
EOF

  cat > app/services/sofa_service.py <<'EOF'
import json
from redis.asyncio import Redis

from sofascore_wrapper.search import Search
from sofascore_wrapper.player import Player
from sofascore_wrapper.team import Team
from sofascore_wrapper.match import Match

from app.core.settings import settings
from app.services.sofa_client import sofa_client


def _cache_key(prefix: str, value: str) -> str:
    return f"sofa:{prefix}:{value}"


async def cached_get(redis: Redis, key: str):
    raw = await redis.get(key)
    if not raw:
        return None
    try:
        return json.loads(raw)
    except Exception:
        return None


async def cached_set(redis: Redis, key: str, data, ttl: int):
    await redis.set(key, json.dumps(data, ensure_ascii=False), ex=ttl)


async def _ensure_api():
    api = sofa_client.api
    if api is None:
        await sofa_client.start()
        api = sofa_client.api
    if api is None:
        raise RuntimeError("Sofa client not started (start failed)")
    return api


async def search_all(redis: Redis, q: str, sport: str | None):
    key = _cache_key("search", f"{sport or 'any'}:{q}")
    cached = await cached_get(redis, key)
    if cached is not None:
        return cached

    api = await _ensure_api()

    search = Search(api, search_string=q)

    # PyPI example uses search_all() without args.
    try:
        data = await search.search_all()
    except TypeError:
        # fallback for versions that accept sport=
        data = await search.search_all(sport=sport)

    await cached_set(redis, key, data, settings.sofa_cache_ttl)
    return data


async def get_player(redis: Redis, player_id: int):
    key = _cache_key("player", str(player_id))
    cached = await cached_get(redis, key)
    if cached is not None:
        return cached

    api = await _ensure_api()

    player = Player(api, player_id)
    data = await player.get_player()
    await cached_set(redis, key, data, settings.sofa_cache_ttl)
    return data


async def get_team(redis: Redis, team_id: int):
    key = _cache_key("team", str(team_id))
    cached = await cached_get(redis, key)
    if cached is not None:
        return cached

    api = await _ensure_api()

    team = Team(api, team_id)
    data = await team.get_team()
    await cached_set(redis, key, data, settings.sofa_cache_ttl)
    return data


async def get_match(redis: Redis, match_id: int):
    key = _cache_key("match", str(match_id))
    cached = await cached_get(redis, key)
    if cached is not None:
        return cached

    api = await _ensure_api()

    match = Match(api, match_id=match_id)
    data = await match.get_match()
    await cached_set(redis, key, data, settings.sofa_cache_ttl)
    return data
EOF
}

write_api() {
  cat > app/schemas/common.py <<'EOF'
from pydantic import BaseModel

class StoreResult(BaseModel):
    stored: bool
    id: int | None = None
EOF

  cat > app/api/routes.py <<'EOF'
from fastapi import APIRouter, Depends, Request, HTTPException
from redis.asyncio import Redis

from app.core.rate_limit import rate_limit
from app.core.settings import settings
from app.services.sofa_service import search_all, get_player, get_team, get_match
from app.db.session import SessionLocal
from app.db.models import Entity
from app.schemas.common import StoreResult

router = APIRouter()

async def get_redis(request: Request) -> Redis:
    # Fallback safe: if startup didn't set app.state.redis, create it here.
    r = getattr(request.app.state, "redis", None)
    if r is None:
        r = Redis.from_url(settings.redis_url, decode_responses=True)
        request.app.state.redis = r
    return r

@router.get("/health")
async def health():
    return {"status": "ok"}

@router.get("/sofa/search")
async def sofa_search(q: str, sport: str | None = None, request: Request = None, redis: Redis = Depends(get_redis)):
    await rate_limit(request, redis)
    return await search_all(redis, q=q, sport=sport)

@router.get("/sofa/player/{player_id}")
async def sofa_player(player_id: int, request: Request = None, redis: Redis = Depends(get_redis)):
    await rate_limit(request, redis)
    return await get_player(redis, player_id)

@router.get("/sofa/team/{team_id}")
async def sofa_team(team_id: int, request: Request = None, redis: Redis = Depends(get_redis)):
    await rate_limit(request, redis)
    return await get_team(redis, team_id)

@router.get("/sofa/match/{match_id}")
async def sofa_match(match_id: int, request: Request = None, redis: Redis = Depends(get_redis)):
    await rate_limit(request, redis)
    return await get_match(redis, match_id)

# ---- Optional persistence (JSONB) ----
@router.post("/store/player/{player_id}", response_model=StoreResult)
async def store_player(player_id: int, request: Request = None, redis: Redis = Depends(get_redis)):
    await rate_limit(request, redis)
    payload = await get_player(redis, player_id)

    async with SessionLocal() as db:
        row = Entity(kind="player", external_id=str(player_id), payload=payload)
        db.add(row)
        await db.commit()
        await db.refresh(row)
        return StoreResult(stored=True, id=row.id)

@router.post("/store/team/{team_id}", response_model=StoreResult)
async def store_team(team_id: int, request: Request = None, redis: Redis = Depends(get_redis)):
    await rate_limit(request, redis)
    payload = await get_team(redis, team_id)

    async with SessionLocal() as db:
        row = Entity(kind="team", external_id=str(team_id), payload=payload)
        db.add(row)
        await db.commit()
        await db.refresh(row)
        return StoreResult(stored=True, id=row.id)

@router.post("/store/match/{match_id}", response_model=StoreResult)
async def store_match(match_id: int, request: Request = None, redis: Redis = Depends(get_redis)):
    await rate_limit(request, redis)
    payload = await get_match(redis, match_id)

    async with SessionLocal() as db:
        row = Entity(kind="match", external_id=str(match_id), payload=payload)
        db.add(row)
        await db.commit()
        await db.refresh(row)
        return StoreResult(stored=True, id=row.id)
EOF

  if [[ "$WITH_SYNC" == "true" ]]; then
    cat > app/api/admin.py <<'EOF'
from fastapi import APIRouter, Request, HTTPException, Depends
from redis.asyncio import Redis

from app.core.settings import settings
from app.core.rate_limit import rate_limit
from app.services.sofa_service import search_all

router = APIRouter(prefix="/admin", tags=["admin"])

async def get_redis(request: Request) -> Redis:
    return request.app.state.redis

def require_key(request: Request):
    key = request.headers.get("X-API-KEY")
    if key != settings.admin_api_key:
        raise HTTPException(status_code=401, detail="unauthorized")

@router.post("/warmup")
async def warmup(q: str = "saka", sport: str | None = "football", request: Request = None, redis: Redis = Depends(get_redis)):
    require_key(request)
    await rate_limit(request, redis)
    data = await search_all(redis, q=q, sport=sport)
    return {"warmed": True, "query": q, "sport": sport, "keys": list((data or {}).keys()) if isinstance(data, dict) else None}
EOF
  fi

  cat > app/main.py <<'EOF'
from contextlib import asynccontextmanager
from fastapi import FastAPI
from redis.asyncio import Redis

from app.core.settings import settings
from app.services.sofa_client import sofa_client
from app.db.init_db import init_db
from app.api.routes import router as api_router

@asynccontextmanager
async def lifespan(app: FastAPI):
    # Redis
    app.state.redis = Redis.from_url(settings.redis_url, decode_responses=True)

    # DB init (simple create_all)
    await init_db()

    # SofaScore client (Playwright/Chromium behind)
    await sofa_client.start()

    yield

    # Shutdown
    await sofa_client.stop()
    await app.state.redis.close()

app = FastAPI(
    title="Football SofaScore API",
    version="1.0.0",
    description="REST API based on sofascore-wrapper (async)",
)

app.include_router(api_router, prefix="/api", tags=["api"])

try:
    from app.api.admin import router as admin_router
    app.include_router(admin_router, prefix="/api")
except Exception:
    pass
EOF
}

write_tests() {
  cat > tests/test_health.py <<'EOF'
from fastapi.testclient import TestClient
from app.main import app

def test_health():
    client = TestClient(app)
    r = client.get("/api/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"
EOF
}

write_docker() {
  cat > docker/Dockerfile <<EOF
FROM mcr.microsoft.com/playwright/python:v1.50.0-jammy

WORKDIR /app

# Playwright needs libs for Chromium. 'install-deps' handles most.
RUN apt-get update && apt-get install -y --no-install-recommends \\
    curl ca-certificates \\
  && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Install Chromium + system deps for Playwright
RUN python -m playwright install-deps chromium && python -m playwright install chromium

COPY . .

ENV APP_PORT=8000
EXPOSE 8000

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
EOF

  cat > docker-compose.yml <<'EOF'
version: "3.8"

services:
  postgres:
    image: postgres:16-alpine
    environment:
      POSTGRES_USER: football_user
      POSTGRES_PASSWORD: password
      POSTGRES_DB: football_db
    ports:
      - "5433:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U football_user -d football_db"]
      interval: 5s
      timeout: 5s
      retries: 20

  redis:
    image: redis:7-alpine
    ports:
      - "6380:6379"
    command: redis-server --appendonly yes
    volumes:
      - redis_data:/data

  api:
    build:
      context: .
      dockerfile: docker/Dockerfile
    env_file:
      - .env
    environment:
      DATABASE_URL: postgresql+asyncpg://football_user:password@postgres:5432/football_db
      REDIS_URL: redis://redis:6379/0
    ports:
      - "${APP_PORT:-8000}:8000"
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_started

EOF

  if [[ "$WITH_NGINX" == "true" ]]; then
    cat >> docker-compose.yml <<'EOF'
  nginx:
    image: nginx:alpine
    ports:
      - "8089:80"
    volumes:
      - ./docker/nginx.conf:/etc/nginx/nginx.conf:ro
    depends_on:
      - api
EOF

    cat > docker/nginx.conf <<'EOF'
events { worker_connections 1024; }
http {
  upstream api_upstream { server api:8000; }
  server {
    listen 80;
    server_name localhost;

    location / {
      proxy_pass http://api_upstream;
      proxy_set_header Host $host;
      proxy_set_header X-Real-IP $remote_addr;
      proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto $scheme;
    }
  }
}
EOF
  fi

  cat >> docker-compose.yml <<'EOF'

volumes:
  postgres_data:
  redis_data:
EOF
}

write_readme() {
  cat > README.md <<EOF
# ⚽ ${PROJECT_NAME} — SofaScore REST API (sofascore-wrapper)

Cette API est basée sur **sofascore-wrapper** (async, Playwright/Chromium). :contentReference[oaicite:6]{index=6}

## 🚀 Lancer
\`\`\`bash
cp .env.example .env
docker compose up --build
\`\`\`

Docs OpenAPI (auto FastAPI) :
- http://localhost:8000/docs
- http://localhost:8000/redoc

## Endpoints principaux
- GET  /api/health
- GET  /api/sofa/search?q=saka&sport=football
- GET  /api/sofa/player/{player_id}
- GET  /api/sofa/team/{team_id}
- GET  /api/sofa/match/{match_id}

Persistance (JSONB, Postgres) :
- POST /api/store/player/{player_id}
- POST /api/store/team/{team_id}
- POST /api/store/match/{match_id}

Rate limit:
- par IP, par minute (config \`RATE_LIMIT_PER_MINUTE\`)

Cache Redis:
- TTL \`SOFA_CACHE_TTL\` (seconds)

$( if [[ "$WITH_SYNC" == "true" ]]; then cat <<'TXT'
## Admin (si activé)
- POST /api/admin/warmup (header \`X-API-KEY\`)

Ex:
\`\`\`bash
curl -X POST "http://localhost:8000/api/admin/warmup?q=saka&sport=football" \\
  -H "X-API-KEY: change-this-key"
\`\`\`
TXT
fi )

## Tests
\`\`\`bash
docker compose run --rm api pytest -q
\`\`\`

## Note Playwright
Le module requiert Playwright + installation Chromium (déjà géré dans le Dockerfile). :contentReference[oaicite:7]{index=7}
EOF
}

print_next_steps() {
  cat <<EOF

🎉 Projet généré : ${PROJECT_NAME}

Prochaines étapes :
  cd ${PROJECT_NAME}
  cp .env.example .env
  docker compose up --build

Docs:
  http://localhost:8000/docs

Exemple:
  curl "http://localhost:8000/api/sofa/search?q=saka&sport=football"

EOF
}

main() {
  parse_args "$@"
  check_docker

  echo "⚽ Génération SofaScore REST API..."
  echo "   - name:   $PROJECT_NAME"
  echo "   - python: $PYTHON_VERSION"
  echo "   - force:  $FORCE"
  echo "   - nginx:  $WITH_NGINX"
  echo "   - sync:   $WITH_SYNC"
  echo "   - lint:   $WITH_LINT"

  prepare_project_dir
  create_structure

  write_gitignore
  write_env_example
  write_requirements
  write_makefile
  write_app_core
  write_sofa_service
  write_api
  write_tests
  write_docker
  write_readme

  log "Génération terminée."
  print_next_steps
}

main "$@"

