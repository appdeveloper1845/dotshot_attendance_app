# MobileFaceNet TFLite Model Directory

Place your production-ready, licensed MobileFaceNet `.tflite` model file in this folder with the name:
`mobile_face_net.tflite`

### Model Requirements:
- **File Name**: `mobile_face_net.tflite`
- **Input Tensor**: Typically `[1, 112, 112, 3]` (Float32, RGB)
- **Output Tensor**: Typically `[1, 128]` or `[1, 192]` (Float32 embedding vector)
- **Pixel Normalization**: Standard `(x - 127.5) / 128.0` or `(x - 127.5) / 127.5`
- **License**: Ensure compliance with your commercial/production license terms before deploying.

The application dynamically detects the model's input dimensions, data types, and output embedding dimensions directly from the `.tflite` metadata without hardcoding.
