allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
    if (project.name != "app") {
        project.plugins.withId("com.android.library") {
            val flutterExt = project(":app").extensions.findByName("flutter")
            val androidExt = project.extensions.findByName("android") as? org.gradle.api.plugins.ExtensionAware
            if (flutterExt != null && androidExt != null && androidExt.extensions.findByName("flutter") == null) {
                androidExt.extensions.add("flutter", flutterExt)
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
