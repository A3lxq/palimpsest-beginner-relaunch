FROM python:3.11-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        openssh-server \
        sudo \
        coreutils \
    && rm -rf /var/lib/apt/lists/* \
    && pip install --no-cache-dir flask==3.0.3

RUN mkdir -p /srv/public/staging /app/templates /app/invoices /app/data

COPY docker/app/app.py /app/app.py
COPY docker/app/templates/ /app/templates/
COPY docker/generate_flags.py /opt/generate_flags.py
COPY docker/public-seed/staging/release-checklist.txt /srv/public/staging/release-checklist.txt
COPY docker/invoices/ /app/invoices/
COPY docker/data/staging_notes.txt /app/data/staging_notes.txt
COPY docker/entrypoint.sh /opt/entrypoint.sh
RUN chmod +x /opt/entrypoint.sh

EXPOSE 5000 22

ENTRYPOINT ["/opt/entrypoint.sh"]
