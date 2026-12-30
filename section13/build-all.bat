@echo off
REM ============================================================
REM  build-all.bat  -  EazyBank section13
REM  1) Builds a Docker image for every service with Jib
REM  2) Pushes every image to Docker Hub
REM  3) Starts the whole stack with docker compose (prod)
REM
REM  Put this file in:  F:\devs\microservices-projects\section13\
REM  Run it from cmd:   build-all.bat
REM  Different tag:     build-all.bat s14
REM  Stop everything:   build-all.bat down
REM  Stop + delete DB/volume data too:  build-all.bat down-all
REM ============================================================

setlocal EnableDelayedExpansion

set "ROOT=%~dp0"

REM ---------- STOP MODE ----------
if /i "%~1"=="down" (
    echo.
    echo ===== [STOP] Stopping and removing all containers =====
    pushd "%ROOT%docker-compose\prod"
    docker compose down
    popd
    echo.
    echo ===== All services stopped. Images and data are kept. =====
    exit /b 0
)
if /i "%~1"=="down-all" (
    echo.
    echo ===== [STOP] Stopping containers AND deleting volumes ^(Keycloak data etc.^) =====
    pushd "%ROOT%docker-compose\prod"
    docker compose down -v
    popd
    echo.
    echo ===== All services stopped and volumes deleted. =====
    exit /b 0
)

set "TAG=%~1"
if "%TAG%"=="" set "TAG=s13"
set "HUB_USER=prateekarya100"

REM  folder name : image name  (image names must be lowercase)
set SERVICES=configserver:configserver eureka:eureka Accounts:accounts Cards:cards Loans:loans gatewayserver:gatewayserver message:message

echo.
echo ===== Using tag: %TAG% =====

REM ---------- 1) BUILD ----------
for %%S in (%SERVICES%) do (
    for /f "tokens=1,2 delims=:" %%A in ("%%S") do (
        echo.
        echo ===== [BUILD] %%A  -^>  %HUB_USER%/%%B:%TAG% =====
        pushd "%ROOT%%%A" || (echo Folder %%A not found & exit /b 1)
        call mvn -q clean compile com.google.cloud.tools:jib-maven-plugin:3.4.2:dockerBuild -DskipTests -Dimage=%HUB_USER%/%%B:%TAG%
        if errorlevel 1 (
            echo.
            echo ***** BUILD FAILED for %%A - stopping. Fix the error above and run again. *****
            popd
            exit /b 1
        )
        popd
    )
)

REM ---------- 2) PUSH ----------
echo.
echo ===== [PUSH] Logging in to Docker Hub (skip if already logged in) =====
docker login
if errorlevel 1 (echo ***** docker login failed - stopping. ***** & exit /b 1)

for %%S in (%SERVICES%) do (
    for /f "tokens=1,2 delims=:" %%A in ("%%S") do (
        echo.
        echo ===== [PUSH] %HUB_USER%/%%B:%TAG% =====
        docker push %HUB_USER%/%%B:%TAG%
        if errorlevel 1 (echo ***** PUSH FAILED for %%B - stopping. ***** & exit /b 1)
    )
)

REM ---------- 3) RUN ----------
echo.
echo ===== [RUN] docker compose up (prod) =====
pushd "%ROOT%docker-compose\prod"
docker compose up -d --force-recreate
popd

echo.
echo ============================================================
echo  DONE. All images built, pushed as :%TAG% and the stack is starting.
echo  Wait 1-2 minutes before testing (Eureka needs time to register).
echo  Check status:  docker ps
echo  Stop all:      build-all.bat down
echo ============================================================
endlocal