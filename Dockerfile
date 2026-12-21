# ---- build stage: SDK image ----
FROM mcr.microsoft.com/dotnet/sdk:11.0 AS build
WORKDIR /src
COPY src/TodoApi/TodoApi.csproj src/TodoApi/
RUN dotnet restore src/TodoApi/TodoApi.csproj
COPY src/TodoApi/ src/TodoApi/
RUN dotnet publish src/TodoApi/TodoApi.csproj -c Release -o /app --no-restore

# ---- runtime stage: samo ASP.NET runtime ----
FROM mcr.microsoft.com/dotnet/aspnet:11.0 AS final
WORKDIR /app
COPY --from=build /app .
ENV ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080
USER $APP_UID
ENTRYPOINT ["dotnet", "TodoApi.dll"]
