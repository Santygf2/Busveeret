FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY compartido ./compartido
COPY servicios/__init__.py ./servicios/__init__.py
COPY servicios/autenticacion_core ./servicios/autenticacion_core

EXPOSE 8001
CMD ["uvicorn", "servicios.autenticacion_core.main:app", "--host", "0.0.0.0", "--port", "8001"]
