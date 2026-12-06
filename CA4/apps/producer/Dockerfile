FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

COPY producer.py .

RUN useradd --create-home --uid 10001 appuser

USER appuser

CMD ["python", "producer.py"]

# CA4 non-root application permissions
USER root
RUN chmod -R a+rX /app
USER 10001
