# Optimiert: Multi-Stage-Build, gecachter Restore-Layer, kleine Runtime, Non-Root.

# ---- Build-Stage ----
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

# Nur die Projektdatei zuerst: der Restore-Layer bleibt gecacht,
# solange sich die Abhaengigkeiten nicht aendern.
COPY UrlShortener.csproj ./
RUN dotnet restore

COPY . .
RUN dotnet publish UrlShortener.csproj -c Release -o /out --no-restore

# ---- Runtime-Stage ----
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app

COPY --from=build /out .

ENV ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080

# Vordefinierter Non-Root-User der .NET-Images
USER $APP_UID

ENTRYPOINT ["dotnet", "UrlShortener.dll"]
