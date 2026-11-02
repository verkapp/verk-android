# JGit charge ses messages et sa configuration par réflexion : on ne l'obfusque pas.
-keep class org.eclipse.jgit.** { *; }
-dontwarn org.eclipse.jgit.**
-dontwarn javax.management.**
-dontwarn java.lang.ProcessHandle
-dontwarn org.ietf.jgss.**
-dontwarn org.slf4j.**
