FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY compartido ./compartido
COPY servicios/__init__.py ./servicios/__init__.py
COPY servicios/viajes_particulares ./servicios/viajes_particulares

EXPOSE 8003
CMD ["uvicorn", "servicios.viajes_particulares.main:app", "--host", "0.0.0.0", "--port", "8003"]
