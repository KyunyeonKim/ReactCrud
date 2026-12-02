# ---------- 1) Build ----------
FROM maven:3.9-eclipse-temurin-11 AS build
WORKDIR /app
COPY pom.xml .
RUN mvn -B -q dependency:go-offline
COPY src ./src
# 테스트(contextLoads)는 DB가 필요해서 이미지 빌드 땐 건너뜀
RUN mvn -B -q package -DskipTests

# ---------- 2) Run ----------
FROM eclipse-temurin:11-jre
WORKDIR /app
COPY --from=build /app/target/*.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
