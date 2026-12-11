FROM public.ecr.aws/docker/library/python:3.12-slim

WORKDIR /app
COPY index.html /app/index.html

EXPOSE 8080
CMD ["python", "-m", "http.server", "8080"]
