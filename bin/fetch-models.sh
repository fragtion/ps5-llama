#!/bin/sh
# Download Inkling-2-Mini and its vision projector into /root/models, checked against Hugging Face's SHA-256.
#   Inkling-2-Mini-UD-IQ2_XXS.gguf   8.5 GB  (unsloth; Hugging Face names the file "...gguf_file")
#   Inkling-2-Mini-mmproj-F16.gguf   0.6 GB  vision
# MODELS=/mnt/ssd/models fetch-models.sh puts them on another drive; then symlink them into /root/models,
# because run-llama.sh names them there.
set -e
B=https://huggingface.co/unsloth/Inkling-2-Mini-GGUF/resolve/main
D=${MODELS:-/root/models}
mkdir -p "$D" && cd "$D"
get() {  # url-path local-name sha256
  wget -c -nv -O "$2.part" "$B/$1"
  echo "$3  $2.part" | sha256sum -c
  mv "$2.part" "$2"
}
[ -e Inkling-2-Mini-UD-IQ2_XXS.gguf ] || get Mainline_Support/Inkling-2-Mini-UD-IQ2_XXS.gguf_file \
  Inkling-2-Mini-UD-IQ2_XXS.gguf 2f953a44281cf861b19ccfdb2ce65f7648e1e92bda4af3729893604fd907c544
[ -e Inkling-2-Mini-mmproj-F16.gguf ] || get mmproj-F16.gguf \
  Inkling-2-Mini-mmproj-F16.gguf 3bff75ffeb2d6e0371ba7bd42e30d26a7d98aea681fa44b03b5a20891cfa2c5f
ls -l "$D"/Inkling-2-Mini-*.gguf
