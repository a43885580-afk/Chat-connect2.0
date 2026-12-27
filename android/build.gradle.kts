allprojects {
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://zego.im") }
        maven { url = uri("https://jitpack.io") }
    }
}

subprojects {
    beforeEvaluate {
        if (project.name == "zego_zim" || project.name == "zego_express_engine") {
            project.extensions.extraProperties.set("jcenter", {
                project.repositories.maven { url = uri("https://bintray.com") }
            })
        }
    }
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
