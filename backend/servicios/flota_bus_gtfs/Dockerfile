FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY compartido ./compartido
COPY servicios/__init__.py ./servicios/__init__.py
COPY servicios/flota_bus_gtfs ./servicios/flota_bus_gtfs

EXPOSE 8002
CMD ["uvicorn", "servicios.flota_bus_gtfs.main:app", "--host", "0.0.0.0", "--port", "8002"]
