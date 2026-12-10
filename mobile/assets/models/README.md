Place trained LiteRT/TFLite models in this directory:

- `strawberry_yolo.tflite` for disease suggestions.
- `strawberry_ripeness.tflite` for ripeness estimates.

Neither model is included until it has been trained and validated by the
project owner. See `ml/README.md` and `ml/ripeness/README.md`. The app uses
the class names embedded in each model; do not rename or fabricate labels.
