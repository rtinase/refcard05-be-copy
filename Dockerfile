# --- Stage 1: Build ---
# Maven ist im Image enthalten: kein Download der Maven-Distribution pro Build
# (der Maven Wrapper lief auf GitHub-Runnern zeitweise in HTTP 429 von Maven Central).
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /app

# Dependencies zuerst: dieser Layer bleibt gecacht, solange sich pom.xml nicht ändert.
COPY pom.xml ./
RUN mvn -B dependency:go-offline

COPY src ./src
RUN mvn -B -q clean package -DskipTests

# --- Stage 2: Runtime ---
# ABSICHTLICH VERWUNDBAR (Trivy-Demo): altes, fest gepinntes Base-Image von Ende 2023
# (Java 21.0.1 auf Alpine 3.18.5). Alpine 3.18 bekommt keine Security-Updates mehr.
# Sicher waere: FROM eclipse-temurin:21-jre-alpine
FROM eclipse-temurin:21.0.1_12-jre-alpine
WORKDIR /app

RUN addgroup -S app && adduser -S app -G app \
 && mkdir /app/uploads && chown app:app /app/uploads
COPY --from=build /app/target/*.jar app.jar

# ABSICHTLICH VERWUNDBAR (Trivy-Demo):
# 1) Kein "USER app" mehr -> der Container laeuft als root (Trivy-Check DS-0002).
# 2) Hartkodierte (erfundene) AWS-Zugangsdaten im Image (Trivy Secret-Scanner).
ENV AWS_ACCESS_KEY_ID=AKIA4RKD7WQZ3TBN6YHM \
    AWS_SECRET_ACCESS_KEY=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

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=40s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/actuator/health || exit 1
ENTRYPOINT ["java", "-jar", "app.jar"]
