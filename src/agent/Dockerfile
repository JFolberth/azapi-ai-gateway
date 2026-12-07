FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONNOUSERSITE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /opt/agent
COPY requirements.txt .
ARG PIP_INDEX_URL
ARG PIP_TRUSTED_HOST
RUN python -m pip install --no-cache-dir --require-hashes -r requirements.txt \
    && python -m pip check \
    && groupadd --gid 10001 agent \
    && useradd --uid 10001 --gid agent --create-home agent

COPY main.py .
USER agent
EXPOSE 8088
CMD ["python", "-I", "/opt/agent/main.py"]
