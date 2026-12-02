# Production image of the back (core/starter-dotnet-api, EXP-1, SEC-7, PRF-3):
# the framework-dependent publication on the reduced ASP.NET Core runtime image
# (Ubuntu chiseled: no shell, no package manager), run as an unprivileged user,
# with a read-only file system possible. Base images pinned by digest (D13).
# Migrations run from the same image, as a separate step: `docker run <image> migrate`.

# The build stage runs on the platform of the machine that builds: the output
# (IL) is the same for every architecture of the final image.
FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:10.0.404-noble@sha256:8c6edfb26c85153f236d26efebd9ad349aec403583f343f201ee67838b23658d AS build
WORKDIR /src
ENV DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
COPY global.json NuGet.config Directory.Build.props Directory.Packages.props .editorconfig ./
COPY src/Api/Api.csproj src/Api/packages.lock.json src/Api/
RUN dotnet restore src/Api/Api.csproj --locked-mode
COPY src/Api/ src/Api/
RUN dotnet publish src/Api/Api.csproj -c Release --no-restore -o /out -p:UseAppHost=false

FROM mcr.microsoft.com/dotnet/aspnet:10.0.15-noble-chiseled@sha256:bcdfe6b8e923ad3d05f01dfa805ab97c99d742823ce030856002a6db38122712
WORKDIR /app
COPY --from=build /out .
# No diagnostic IPC (it writes to /tmp, read-only in production).
ENV LISTEN_HOST=0.0.0.0 PORT=8000 DOTNET_EnableDiagnostics=0
EXPOSE 8000
USER 1654:1654
ENTRYPOINT ["dotnet", "Api.dll"]
