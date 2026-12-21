# Compact Banking Platform

Public capability project for Kobol Java 8 and Java 17.

It validates:

- records and modules;
- state-machine flow;
- jobs, chunk batch, and durable workflows;
- transactions;
- JDBC pool 8, RabbitMQ, and Kafka 8;
- rules;
- observability;
- resilience.

PostgreSQL, RabbitMQ, and Kafka come from Testcontainers. The project never uses
a host database or broker.

## Verify

```powershell
.\verify.ps1 -Target all
.\..\..\..\..\..\kobol\gradlew.bat -p .\validation test
```
