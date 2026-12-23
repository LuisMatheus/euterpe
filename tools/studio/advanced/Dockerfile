FROM python:3.11-slim
RUN apt-get update && apt-get install -y --no-install-recommends default-jre-headless libgl1 libglib2.0-0 && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir 'score-reader==0.2.5' 'fastapi==0.115.12' 'uvicorn==0.34.2'
RUN apt-get update && apt-get install -y --no-install-recommends libharfbuzz0b fontconfig fonts-dejavu-core && rm -rf /var/lib/apt/lists/*
ENV CUDA_VISIBLE_DEVICES=-1 TF_CPP_MIN_LOG_LEVEL=3 TF_NUM_INTRAOP_THREADS=2 TF_NUM_INTEROP_THREADS=1 OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=2
WORKDIR /app
COPY worker.py ./
RUN useradd --create-home studio
USER studio
EXPOSE 8000
CMD ["uvicorn", "worker:app", "--host", "0.0.0.0", "--port", "8000"]
