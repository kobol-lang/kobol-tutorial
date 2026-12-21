# Banking Capability Projects

The banking projects prefer native Kobol verbs:

- `DEFINE FLOW`, `START FLOW`, and `SEND EVENT`;
- `EVALUATE POLICY`;
- `WITH OPERATION` and `RECORD METRIC`;
- `TRANSACTION`;
- `PUBLISH`;
- `CONSUME`, `RETRY MESSAGE`, and `REJECT MESSAGE`.
- `AUTHENTICATE TOKEN` and `GENERATE OPENAPI`;
- `WITH RETRY` and `WITH TIMEOUT`;
- `START JOB` and `SCHEDULE JOB`;
- `DEFINE DURABLE WORKFLOW` and `WAIT FOR EVENT`.

Direct Java interop remains only where Kobol has no native verb yet:

- batch execution;
- durable runtime start and signal;
- health and audit ports;
- construction of runtime adapters;
- Testcontainers lifecycle.

The adapter matrix is intentional:

| Area | Java 8/17 | Java 21 |
|---|---|---|
| Flow | core, state machine, jobs, batch, durable | same |
| Data | core, JDBC, pool-8, messaging, RabbitMQ, Kafka 8 | core, JDBC, pool, JPA, Hibernate, messaging, RabbitMQ, Kafka |
| Observe | core | core, OpenTelemetry |
| Rules | core | core, Drools |
| API | not applicable by JVM floor | security, OpenAPI |
| Resilience | core | core, Resilience4j |

The Kobol source never constructs infrastructure. The Java harness starts
PostgreSQL, RabbitMQ, and Kafka through Testcontainers.
