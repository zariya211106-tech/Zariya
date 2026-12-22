# ONNX Runtime's JNI library looks up its Java classes, fields and methods by name
# (e.g. ai/onnxruntime/TensorInfo). If R8 renames or strips them, the native code
# aborts the process as soon as the QR model loads, crashing release builds only.
-keep class ai.onnxruntime.** { *; }
