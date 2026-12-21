# Java 21 Banking Platform

Public capability project for Kobol Java 21.

It validates:

- records and modules;
- state-machine flow;
- jobs, chunk batch, and durable workflows;
- transactions;
- JDBC pooling, JPA, Hibernate, RabbitMQ, and Kafka;
- core rules and Drools;
- core observability and OpenTelemetry;
- token security, CORS, and API security;
- OpenAPI;
- core resilience and Resilience4j.

PostgreSQL, RabbitMQ, and Kafka come from Testcontainers. The project never uses
a host database or broker.

## Verify

```powershell
.\verify.ps1
.\..\..\..\..\..\kobol\gradlew.bat -p .\validation test
```
