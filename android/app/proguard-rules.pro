# 两三句 V1.0.2：sherpa-onnx 的 JNI 通过 JVM 反射按字段名读取配置对象，
# release 构建开启 R8 混淆后字段名被改写会报 "Failed to get field ID for decodingMethod"，
# 导致真机上语音转文字总是失败。这里整包保留 sherpa-onnx 的 Java/Kotlin 类与字段。
-keep class com.k2fsa.sherpa.onnx.** { *; }
-keepclasseswithmembernames class * {
    native <methods>;
}