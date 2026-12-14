plugins {
    kotlin("jvm") version "2.0.21"
    `java-library`
}

group = "com.prtmax"
version = "2.0.0"

repositories {
    mavenCentral()
}

dependencies {
    api("net.java.dev.jna:jna:5.15.0")
    testImplementation(kotlin("test"))
}

kotlin {
    jvmToolchain(17)
}

tasks.test {
    useJUnitPlatform()
}
