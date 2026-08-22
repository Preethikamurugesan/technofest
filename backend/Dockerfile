FROM python:3.12-slim
WORKDIR /service
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY retina_api ./retina_api
EXPOSE 8000
CMD ["uvicorn", "retina_api.main:app", "--host", "0.0.0.0", "--port", "8000"]
