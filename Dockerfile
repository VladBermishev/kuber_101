FROM maven:3.9-eclipse-temurin-21-alpine AS build
WORKDIR /src
COPY pom.xml .
COPY src src
RUN mvn -B -ntp package
RUN jlink --add-modules java.base,java.logging,java.naming,java.management,java.instrument,java.sql,java.net.http,java.security.jgss,java.desktop,jdk.unsupported,jdk.crypto.ec,jdk.management \
    --strip-debug --no-header-files --no-man-pages --compress=zip-9 --output /runtime
RUN tar -czf /runtime.tar.gz -C /runtime .

FROM alpine:3.22
RUN apk add --no-cache libstdc++
COPY --from=build /runtime.tar.gz /opt/runtime.tar.gz
COPY --from=build /src/target/sentiment-1.0.jar /app.jar
USER 10001:10001
EXPOSE 8080 8081
ENTRYPOINT ["sh","-ec","runtime=$(mktemp -d) && tar -xzf /opt/runtime.tar.gz -C \"$runtime\" && exec \"$runtime/bin/java\" -jar /app.jar \"$@\"","sentiment"]
