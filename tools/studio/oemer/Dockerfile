FROM python:3.10-slim
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates libgomp1 && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir 'numpy==1.23.5' 'scipy==1.10.1' 'scikit-learn==1.2.0' 'opencv-python-headless==4.8.1.78' 'matplotlib==3.7.5' 'Pillow==9.5.0' 'onnxruntime==1.17.3' 'fastapi==0.115.12' 'uvicorn==0.34.2' && pip install --no-cache-dir --no-deps 'oemer==0.1.8'
RUN modeldir="$(python -c 'import oemer; print(oemer.MODULE_PATH)')/checkpoints" && \
    curl -fsSL --retry 3 https://github.com/BreezeWhite/oemer/releases/download/checkpoints/1st_model.onnx -o "$modeldir/unet_big/model.onnx" && \
    echo '37512e858731096439746f60b377c049f07055b4a23ec6eb9a178ce92cfba174  '"$modeldir/unet_big/model.onnx" | sha256sum -c - && \
    curl -fsSL --retry 3 https://github.com/BreezeWhite/oemer/releases/download/checkpoints/2nd_model.onnx -o "$modeldir/seg_net/model.onnx" && \
    echo 'ed2e1a86ea75712ee6cdc740e96f7a36753543cf9bb980227c071c9256d9d82e  '"$modeldir/seg_net/model.onnx" | sha256sum -c -
ENV OMP_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2 MKL_NUM_THREADS=2 CUDA_VISIBLE_DEVICES=-1
WORKDIR /app
COPY worker.py ./
RUN useradd --create-home studio
USER studio
CMD ["uvicorn", "worker:app", "--host", "0.0.0.0", "--port", "8000"]
