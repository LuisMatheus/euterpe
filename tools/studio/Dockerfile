FROM python:3.12-slim
RUN apt-get update && apt-get install -y --no-install-recommends poppler-utils tesseract-ocr luajit && rm -rf /var/lib/apt/lists/*
WORKDIR /app
ENV PYTHONPATH=/app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY studio.py visualocr.py harmony.py projects.py enhance.py guided.py tabmodel.py app.py cli.py ./
COPY advanced/worker.py ./advanced/worker.py
COPY oemer/worker.py ./oemer/worker.py
COPY guitar/worker.py ./guitar/worker.py
COPY static ./static
COPY schema ./schema
RUN useradd --create-home studio && mkdir -p /data && chown studio:studio /data
USER studio
EXPOSE 3000
CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "3000"]
