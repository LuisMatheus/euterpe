FROM python:3.11-slim
RUN pip install --no-cache-dir torch==2.5.1 torchvision==0.20.1 --index-url https://download.pytorch.org/whl/cpu
RUN pip install --no-cache-dir 'timm==1.0.15' 'Pillow==11.2.1' 'fastapi==0.115.12' 'uvicorn==0.34.2'
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates && rm -rf /var/lib/apt/lists/*
RUN mkdir -p /opt/guitar/scripts /opt/guitar/model && \
    base='https://huggingface.co/spaces/kk9293/guitar-tab-omr/resolve/db9d40b3c5a686f875cbc0e4e48af63f4ac75187/scripts' && \
    for name in guitar_omr_infer.py guitar_omr_eval.py guitar_omr_dataset_smoke.py guitar_omr_train.py; do curl -fsSL --retry 3 "$base/$name" -o "/opt/guitar/scripts/$name"; done && \
    echo 'f3fb679bbef3a634a02566b7cc7b36746237f7eca71a4f78c6c91c935b234aed  /opt/guitar/scripts/guitar_omr_infer.py' | sha256sum -c - && \
    echo 'da2bf2e41aa76ecb345f12cc3fc745263eddcee7d78337467fa2800b2b0e7d24  /opt/guitar/scripts/guitar_omr_eval.py' | sha256sum -c - && \
    echo '856f269bd545430046339b31a46ce0dc41fb0a8b1624e2287c91d9a76155efeb  /opt/guitar/scripts/guitar_omr_dataset_smoke.py' | sha256sum -c - && \
    echo '2c268da08bc3c65d448b1ed584967390679de656ea055709eae1a4adf3059e18  /opt/guitar/scripts/guitar_omr_train.py' | sha256sum -c -
RUN base='https://huggingface.co/kk9293/guitar-tab-omr/resolve/cf0aa64313e981e3c4337e322df6540958a55e1d' && \
    for name in best.pt config.json vocab.json; do curl -fsSL --retry 3 "$base/$name" -o "/opt/guitar/model/$name"; done && \
    echo '833a45752eb99cf525ec2744c20d93175540b487f162caa38e554fc3c7fb0f7e  /opt/guitar/model/best.pt' | sha256sum -c - && \
    echo 'e01b646883b09556ac2a0b485ad951b4cbcfec5264347e6074ab5c0731459e36  /opt/guitar/model/config.json' | sha256sum -c - && \
    echo '1ef093ed50e391f02cfa95d4da98600749c6822b839ad1cc586af46922cfb1e3  /opt/guitar/model/vocab.json' | sha256sum -c -
# The checkpoint already contains encoder weights. Disable a second network
# download and require PyTorch's restricted checkpoint loader.
RUN python -c 'from pathlib import Path; p=Path("/opt/guitar/scripts/guitar_omr_infer.py"); s=p.read_text(); a="weights_only=False"; b="checkpoint_args = checkpoint[\"config\"][\"args\"]"; assert s.count(a)==1 and s.count(b)==1; p.write_text(s.replace(a,"weights_only=True").replace(b,b+"\n    checkpoint_args[\"pretrained_encoder\"] = False"))'
ENV OMP_NUM_THREADS=2 OPENBLAS_NUM_THREADS=2 CUDA_VISIBLE_DEVICES=-1 PYTHONDONTWRITEBYTECODE=1 HOME=/tmp
WORKDIR /app
COPY worker.py ./
RUN useradd --create-home studio
USER studio
CMD ["uvicorn", "worker:app", "--host", "0.0.0.0", "--port", "8000"]
