package org.kobol_lang.tutorial.banking;

import org.junit.jupiter.api.Test;
import org.kobol_lang.api.openapi.ApiEndpoint;
import org.kobol_lang.api.openapi.ApiResponse;
import org.kobol_lang.api.openapi.ApiSchema;
import org.kobol_lang.api.openapi.EndpointCatalog;
import org.kobol_lang.api.openapi.HttpMethod;
import org.kobol_lang.api.openapi.OpenApiMetadata;
import org.kobol_lang.api.openapi.SwaggerOpenApiGenerator;
import org.kobol_lang.api.security.SecurityPrincipal;
import org.kobol_lang.api.security.TokenValidator;
import org.kobol_lang.api.security.CorsPolicy;
import org.kobol_lang.api.security.CorsRequest;
import org.kobol_lang.data.TransactionOptions;
import org.kobol_lang.data.PoolConfig;
import org.kobol_lang.data.jdbc.JdbcTransactionManager;
import org.kobol_lang.data.pool.HikariDataSourceProvider;
import org.kobol_lang.data.hibernate.HibernateRuntime;
import org.kobol_lang.data.hibernate.HibernateSettings;
import org.kobol_lang.data.jpa.FetchPlan;
import org.kobol_lang.data.jpa.JpaRepository;
import org.kobol_lang.flow.FlowRuntimes;
import org.kobol_lang.flow.KobolFlow;
import org.kobol_lang.flow.JobDefinition;
import org.kobol_lang.flow.WorkflowDefinition;
import org.kobol_lang.flow.WorkflowDecision;
import org.kobol_lang.flow.batch.BatchJob;
import org.kobol_lang.flow.batch.BatchResult;
import org.kobol_lang.flow.batch.LocalBatchRuntime;
import org.kobol_lang.flow.durable.TemporalWorkflowRuntime;
import org.kobol_lang.flow.durable.TemporalWorkflowWorker;
import org.kobol_lang.flow.jobs.JobRunrRuntime;
import org.kobol_lang.messaging.Acknowledgement;
import org.kobol_lang.messaging.MessageEnvelope;
import org.kobol_lang.messaging.rabbitmq.RabbitMqConnectionSettings;
import org.kobol_lang.messaging.rabbitmq.RabbitMqConsumer;
import org.kobol_lang.messaging.rabbitmq.RabbitMqPublisher;
import org.kobol_lang.messaging.rabbitmq.RabbitMqSettings;
import org.kobol_lang.messaging.rabbitmq.RabbitMqTopology;
import org.kobol_lang.messaging.kafka.KafkaConnectionSettings;
import org.kobol_lang.messaging.kafka.KafkaConsumer;
import org.kobol_lang.messaging.kafka.KafkaConsumerSettings;
import org.kobol_lang.messaging.kafka.KafkaPublisher;
import org.kobol_lang.messaging.kafka.KafkaPublisherSettings;
import org.kobol_lang.messaging.kafka.KafkaTopic;
import org.kobol_lang.observe.Tracer;
import org.kobol_lang.observe.otel.OtelObserve;
import org.kobol_lang.rules.Facts;
import org.kobol_lang.rules.PolicyVersion;
import org.kobol_lang.rules.RulePolicyRegistry;
import org.kobol_lang.rules.RuleRequest;
import org.kobol_lang.rules.drools.DrlPolicyLoader;
import org.kobol_lang.rules.drools.DrlSource;
import org.kobol_lang.resilience.Resilience;
import org.kobol_lang.resilience.resilience4j.Resilience4jResilience;
import org.postgresql.ds.PGSimpleDataSource;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.containers.RabbitMQContainer;
import org.testcontainers.kafka.KafkaContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import io.opentelemetry.api.OpenTelemetry;
import io.temporal.testing.TestWorkflowEnvironment;
import org.jobrunr.jobs.mappers.JobMapper;
import org.jobrunr.scheduling.JobScheduler;
import org.jobrunr.storage.InMemoryStorageProvider;
import org.jobrunr.utils.mapper.JsonMapperFactory;

import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

@Testcontainers(disabledWithoutDocker = true)
class Banking21IntegrationTest {
    @Container
    static final PostgreSQLContainer<?> POSTGRES =
        new PostgreSQLContainer<>("postgres:17");

    @Container
    static final RabbitMQContainer RABBIT =
        new RabbitMQContainer("rabbitmq:4");

    @Container
    static final KafkaContainer KAFKA =
        new KafkaContainer("apache/kafka:4.0.1");

    @Test
    void exercisesJava21BankingCapabilities() throws Exception {
        PGSimpleDataSource dataSource = new PGSimpleDataSource();
        dataSource.setURL(POSTGRES.getJdbcUrl());
        dataSource.setUser(POSTGRES.getUsername());
        dataSource.setPassword(POSTGRES.getPassword());

        int value = new JdbcTransactionManager(dataSource).execute(
            TransactionOptions.defaults(),
            unit -> unit.resource(java.sql.Connection.class)
                .prepareStatement("SELECT 1")
                .executeQuery()
                .next() ? 1 : 0
        );
        assertEquals(1, value);

        PoolConfig poolConfig = PoolConfig.builder(POSTGRES.getJdbcUrl())
            .username(POSTGRES.getUsername())
            .password(POSTGRES.getPassword())
            .driverClassName("org.postgresql.Driver")
            .maximumPoolSize(2)
            .minimumIdle(1)
            .build();
        try (HikariDataSourceProvider pool = new HikariDataSourceProvider(poolConfig)) {
            assertEquals(Integer.valueOf(1), new JdbcTransactionManager(pool.dataSource()).execute(
                TransactionOptions.defaults(),
                unit -> unit.resource(java.sql.Connection.class)
                    .prepareStatement("SELECT 1")
                    .executeQuery()
                    .next() ? 1 : 0
            ));
        }

        new JdbcTransactionManager(dataSource).execute(TransactionOptions.defaults(), unit -> {
            unit.resource(java.sql.Connection.class).prepareStatement(
                "CREATE TABLE IF NOT EXISTS tutorial_accounts " +
                    "(id BIGINT PRIMARY KEY, version BIGINT NOT NULL, owner VARCHAR(80) NOT NULL)"
            ).execute();
            return null;
        });
        HibernateSettings hibernateSettings = HibernateSettings.builder()
            .unitName("banking-tutorial")
            .jdbcUrl(POSTGRES.getJdbcUrl())
            .credentials(POSTGRES.getUsername(), POSTGRES.getPassword())
            .entityClass(TutorialAccountEntity.class)
            .schemaAction(HibernateSettings.SchemaAction.VALIDATE)
            .build();
        try (HibernateRuntime hibernate = new HibernateRuntime(hibernateSettings)) {
            TutorialAccountEntity stored = hibernate.execute(TransactionOptions.defaults(), unit -> {
                JpaRepository<TutorialAccountEntity, Long> repository =
                    hibernate.repository(
                        unit,
                        TutorialAccountEntity.class,
                        Long.class,
                        FetchPlan.none()
                    );
                repository.save(new TutorialAccountEntity(21L, "Ada"));
                return repository.find(21L).orElseThrow();
            });
            assertEquals("Ada", stored.getOwner());
        }

        var flow = FlowRuntimes.flowRuntime("local");
        flow.start(KobolFlow.flow("Payment")
            .initial("Received")
            .finalState("Posted")
            .on("Received", "Post", "Posted")
            .build());
        assertTrue(flow.send("Post"));

        InMemoryStorageProvider storage = new InMemoryStorageProvider();
        storage.setJobMapper(new JobMapper(JsonMapperFactory.createJsonMapper()));
        JobRunrRuntime jobs = JobRunrRuntime.create(new JobScheduler(storage));
        jobs.schedule(new JobDefinition("reconcile", context -> { }), "0 1 * * *");
        assertEquals(1, storage.getRecurringJobs().size());
        storage.close();

        ArrayDeque<Integer> settlements = new ArrayDeque<>(Arrays.asList(1, 2, 3));
        BatchResult batch = new LocalBatchRuntime().run(new BatchJob<Integer>(
            "settlement",
            2,
            context -> settlements.poll(),
            (item, context) -> item,
            (items, context) -> { }
        ), Collections.emptyMap());
        assertEquals(3, batch.getProcessedCount());

        TestWorkflowEnvironment environment = TestWorkflowEnvironment.newInstance();
        try {
            TemporalWorkflowWorker worker = new TemporalWorkflowWorker(
                environment.getWorkflowClient(),
                "banking-21"
            );
            WorkflowDefinition workflow = new WorkflowDefinition(
                "Settlement",
                "New",
                (context, step) -> "New".equals(step)
                    ? WorkflowDecision.waitFor("Paid")
                    : WorkflowDecision.finish()
            );
            worker.register(workflow);
            environment.start();
            worker.start();
            TemporalWorkflowRuntime workflows = new TemporalWorkflowRuntime(
                environment.getWorkflowClient(),
                "banking-21"
            );
            String executionId = workflows.start(workflow);
            assertEquals(executionId, workflows.signal(executionId, "Paid"));
            worker.close();
        } finally {
            environment.close();
        }

        SecurityPrincipal principal =
            TokenValidator.accepting("banking-service").validate("token");
        assertNotNull(principal);
        assertTrue(CorsPolicy.builder()
            .allowOrigin("https://banking.example.test")
            .allowMethod("POST")
            .build()
            .evaluate(CorsRequest.crossOrigin(
                "https://banking.example.test",
                "POST"
            ))
            .allowed());

        String document = new SwaggerOpenApiGenerator().generate(
            OpenApiMetadata.builder("Banking API", "0.1.6").build(),
            EndpointCatalog.of(List.of(
                ApiEndpoint.builder(HttpMethod.POST, "/payments", "createPayment")
                    .response(ApiResponse.json("201", "Created", ApiSchema.object()))
                    .build()
            ))
        );
        assertTrue(document.contains("/payments"));

        assertEquals(1, Resilience.noop().timeout(
            "banking.lookup",
            org.kobol_lang.resilience.TimeoutPolicy.ofDefaults(),
            () -> 1
        ));
        Tracer.noop().startSpan("banking.payment").end();
        OtelObserve.from(OpenTelemetry.noop(), "banking-21")
            .tracer()
            .startSpan("banking.otel")
            .end();

        PolicyVersion policyVersion = PolicyVersion.of("payment-limit", "1");
        String drl = "package org.kobol_lang.tutorial.banking\n"
            + "import org.kobol_lang.rules.RuleContext\n"
            + "global org.kobol_lang.rules.RuleContext kobolContext\n"
            + "rule \"allow\" when then kobolContext.emit(\"approved\", true); end\n";
        RulePolicyRegistry policies = new RulePolicyRegistry(
            new DrlPolicyLoader(
                policyVersion,
                Collections.singletonList(DrlSource.of("payment-limit.drl", drl))
            )
        );
        policies.reload();
        assertEquals(policyVersion, policies.evaluate(
            policyVersion,
            RuleRequest.of("payment", Facts.empty())
        ).getPolicyVersion());

        ExecutorService executor = Executors.newSingleThreadExecutor();
        try {
            assertEquals("ok", new Resilience4jResilience(executor).retry(
                "banking.retry",
                org.kobol_lang.resilience.RetryPolicy.ofDefaults(),
                () -> "ok"
            ));
        } finally {
            executor.shutdownNow();
        }

        CountDownLatch received = new CountDownLatch(1);
        RabbitMqTopology topology = RabbitMqTopology.builder(
                "banking-queue-21",
                "banking-exchange-21",
                "payment.created"
            )
            .retryDelay(Duration.ofSeconds(1))
            .build();
        RabbitMqSettings settings = RabbitMqSettings.builder(
                RabbitMqConnectionSettings.fromUri(RABBIT.getAmqpUrl()),
                topology
            )
            .shutdownTimeout(Duration.ofSeconds(2))
            .build();
        try (RabbitMqPublisher publisher = new RabbitMqPublisher(settings);
             RabbitMqConsumer consumer = new RabbitMqConsumer(settings, message -> {
                 received.countDown();
                 return Acknowledgement.ACK;
             })) {
            consumer.start();
            publisher.publish(MessageEnvelope.builder(
                    "payment-21",
                    topology.getExchange(),
                    "ok".getBytes(StandardCharsets.UTF_8),
                    Instant.now()
                )
                .routingKey(topology.getRoutingKey())
                .build());
            assertTrue(received.await(5, TimeUnit.SECONDS));
        }

        KafkaConnectionSettings kafkaConnection = KafkaConnectionSettings
            .builder(KAFKA.getBootstrapServers())
            .clientId("banking-21")
            .build();
        KafkaTopic kafkaTopic = KafkaTopic.builder("banking-" + UUID.randomUUID()).build();
        CountDownLatch kafkaReceived = new CountDownLatch(1);
        KafkaPublisherSettings publisherConfig = KafkaPublisherSettings.builder(
                kafkaConnection,
                kafkaTopic
            )
            .deliveryTimeout(Duration.ofSeconds(20))
            .closeTimeout(Duration.ofSeconds(10))
            .build();
        KafkaConsumerSettings consumerConfig = KafkaConsumerSettings.builder(
                kafkaConnection,
                kafkaTopic,
                "banking-" + UUID.randomUUID()
            )
            .autoOffsetReset("earliest")
            .pollTimeout(Duration.ofMillis(250))
            .shutdownTimeout(Duration.ofSeconds(10))
            .build();
        try (KafkaPublisher publisher = new KafkaPublisher(publisherConfig);
             KafkaConsumer consumer = new KafkaConsumer(consumerConfig, message -> {
                 kafkaReceived.countDown();
                 return Acknowledgement.ACK;
             })) {
            consumer.start();
            publisher.publish(MessageEnvelope.builder(
                    "kafka-payment-21",
                    kafkaTopic.getName(),
                    "ok".getBytes(StandardCharsets.UTF_8),
                    Instant.now()
                )
                .routingKey("account-21")
                .build());
            assertTrue(kafkaReceived.await(20, TimeUnit.SECONDS));
        }
    }
}
