plugins {
    java
}

repositories {
    maven {
        name = "CentralSnapshots"
        url = uri("https://central.sonatype.com/repository/maven-snapshots/")
        mavenContent {
            snapshotsOnly()
        }
    }
    mavenCentral()
}

java {
    toolchain {
        languageVersion.set(JavaLanguageVersion.of(21))
    }
}

dependencies {
    implementation("org.kobol-lang.flow:kobol-flow-core:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.flow:kobol-flow-sm:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.flow:kobol-flow-jobs:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.flow:kobol-flow-batch:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.flow:kobol-flow-durable:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.data:kobol-data-core:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.data:kobol-data-jdbc:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.data:kobol-data-pool:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.data:kobol-data-jpa:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.data:kobol-data-hibernate:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.data:kobol-data-messaging:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.data:kobol-data-rabbitmq:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.data:kobol-data-kafka:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.observe:kobol-observe-core:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.observe:kobol-observe-otel:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.rules:kobol-rules-core:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.rules:kobol-rules-drools:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.api:kobol-api-security:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.api:kobol-api-openapi:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.resilience:kobol-resilience-core:0.1.6-SNAPSHOT")
    implementation("org.kobol-lang.resilience:kobol-resilience4j:0.1.6-SNAPSHOT")
    implementation("org.postgresql:postgresql:42.7.15")

    testImplementation(platform("org.testcontainers:testcontainers-bom:2.0.5"))
    testImplementation("org.testcontainers:testcontainers")
    testImplementation("org.testcontainers:testcontainers-postgresql")
    testImplementation("org.testcontainers:testcontainers-rabbitmq")
    testImplementation("org.testcontainers:testcontainers-kafka")
    testImplementation("io.temporal:temporal-testing:1.41.1")
    testImplementation("org.testcontainers:testcontainers-junit-jupiter")
    testImplementation(platform("org.junit:junit-bom:6.1.3"))
    testImplementation("org.junit.jupiter:junit-jupiter")
    testRuntimeOnly("org.junit.platform:junit-platform-launcher")
}

tasks.test {
    useJUnitPlatform()
}
