FROM mcr.microsoft.com/dotnet/sdk:8.0 AS build
WORKDIR /src
COPY relay/ ./relay/
COPY assets/siege-card-back.png ./assets/siege-card-back.png
RUN dotnet publish relay/SiegeRelay.csproj -c Release -o /app

FROM mcr.microsoft.com/dotnet/aspnet:8.0
WORKDIR /app
COPY --from=build /app ./
ENV ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080
ENTRYPOINT ["dotnet", "SiegeRelay.dll"]
