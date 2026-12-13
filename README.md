# URL Shortener

A small ASP.NET Core 10 API to create short links and store them in Postgres.
A `GET /{code}` request redirects to the original URL and increments a click counter, so persistence is easy to see.

- Swagger UI at `/swagger`
- PostgreSQL via EF Core (with a checked-in migration)
- One entity, four link endpoints, one redirect endpoint
- Two Dockerfiles: a naively written one and an optimized one

## Endpoints

| Method | Path | Description |
|---|---|---|
| `POST` | `/api/links` | Create a short link |
| `GET` | `/api/links` | List all short links |
| `GET` | `/api/links/{code}` | Get one short link |
| `DELETE` | `/api/links/{code}` | Delete a short link |
| `GET` | `/{code}` | Redirect to the original URL (HTTP 302) |
| `GET` | `/healthz` | App + database health |

Two links are seeded on first start: `/dotnet` and `/docker`.

## Project layout

```text
url-shortener/
├── Program.cs                     # app setup, Swagger, startup migration + seed
├── Endpoints/LinkEndpoints.cs     # all endpoints
├── Models/ShortLink.cs
├── Contracts/LinkContracts.cs     # request/response records
├── Data/
│   ├── ShortLinkDbContext.cs
│   ├── ShortLinkDbContextFactory.cs  # for `dotnet ef`
│   └── Migrations/
└── .env.example
```

## Requirements

Docker with Compose v2 (the `docker compose` command). To run the
API outside Docker you need the .NET 10 SDK and a PostgreSQL 17 instance.

## Docker

### Dateien

| Datei | Zweck |
|---|---|
| `Dockerfile.inefficient` | Absichtlich naiv geschriebenes Dockerfile |
| `Dockerfile` | Optimiertes Dockerfile (Multi-Stage-Build) |
| `docker-compose.yml` | Startet die App und eine Postgres-Datenbank |
| `.dockerignore` | Hält Build-Reste (`bin/`, `obj/`, `.git`) aus dem Image |
| `.github/workflows/docker-publish.yml` | GitHub Action: baut das Image und veröffentlicht es |

### Starten

```bash
docker compose up --build
```

Danach erreichbar unter:

- Swagger: http://localhost:8080/swagger
- Health-Check: http://localhost:8080/healthz
- Short-URL: http://localhost:8080/dotnet

Beenden mit `docker compose down` (mit `-v` wird auch die Datenbank gelöscht).

### Vergleich der beiden Dockerfiles

| | `Dockerfile.inefficient` | `Dockerfile` (optimiert) |
|---|---|---|
| Image-Größe | 1,23 GB | 246 MB |
| Basis des Endimages | `dotnet/sdk` | `dotnet/aspnet` |
| `dotnet restore` nach Codeänderung | neu ausgeführt (58,8 s) | `CACHED` (0 s) |
| Gesamtzeit nach Codeänderung | 79,6 s | 17,5 s |
| Läuft als | root | Non-Root-User |

**Warum das optimierte Dockerfile besser ist:**

1. **Multi-Stage-Build:** Gebaut wird im großen SDK-Image. Ins Endimage kommt nur das fertige Ergebnis auf Basis der kleinen Runtime. Compiler und Quellcode sind nicht mehr enthalten, das Image ist dadurch kleiner und hat weniger Angriffsfläche.
2. **Layer-Caching:** Zuerst wird nur die `.csproj` kopiert und `dotnet restore` ausgeführt. Solange sich die Abhängigkeiten nicht ändern, kommt dieser Schritt aus dem Cache. Beim ineffizienten Dockerfile steht `COPY . .` vor dem Restore, daher werden bei jeder Codeänderung alle Pakete neu geladen.
3. **Non-Root-User:** Die App läuft nicht als root im Container.

### Compose

- `db`: Postgres 17 mit Volume `pgdata` (Daten bleiben nach einem Neustart erhalten) und Healthcheck.
- `app`: startet erst, wenn die Datenbank gesund ist (`depends_on` mit `service_healthy`). Die Verbindung läuft über die Umgebungsvariable `ConnectionStrings__Default` mit dem Host `db`.

### GitHub Action

Bei jedem Push auf `main` baut die Pipeline das Image und veröffentlicht es in der GitHub Container Registry:

```
ghcr.io/marcelhehenberger/docker_url_short:latest
```