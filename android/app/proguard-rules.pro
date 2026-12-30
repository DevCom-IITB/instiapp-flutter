-keep class com.builttoroam.devicecalendar.** { *; }

# Retrofit 2.3 and Gson reflect on the mess widget's API and response models.
-keepattributes Signature,RuntimeVisibleAnnotations,RuntimeVisibleParameterAnnotations,AnnotationDefault
-keep interface app.insti.api.RetrofitInterface { *; }
-keep,allowobfuscation interface retrofit2.Call
-keep class app.insti.api.model.HostelMessMenu { *; }
-keep class app.insti.api.model.MessMenu { *; }
-keep class app.insti.api.model.MenuLastUpdated { *; }
