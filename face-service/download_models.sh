#!/usr/bin/env bash
# Unduh model YuNet (deteksi) dan SFace (pengenalan) dari repo resmi opencv_zoo.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p models
BASE=https://github.com/opencv/opencv_zoo/raw/main/models
download() {
  local target="models/$1" url="$2"
  if [ -s "$target" ]; then echo "Sudah ada: $target"; return; fi
  curl -fSL -o "$target.part" "$url" && mv "$target.part" "$target"
  echo "Terunduh: $target"
}
download face_detection_yunet_2023mar.onnx "$BASE/face_detection_yunet/face_detection_yunet_2023mar.onnx"
download face_recognition_sface_2021dec.onnx "$BASE/face_recognition_sface/face_recognition_sface_2021dec.onnx"
