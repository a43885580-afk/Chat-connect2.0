allprojects {
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://zego.im") }
        maven { url = uri("https://jitpack.io") }
    }
}

gradle.beforeProject {
    val repos = project.repositories as? org.gradle.api.plugins.ExtensionAware
    repos?.extensions?.extraProperties?.set("jcenter", object : groovy.lang.Closure<Any?>(this) {
        fun doCall() {
            project.repositories.mavenCentral()
        }
    })
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
