FROM python:3.15-slim@sha256:b70a7fb3e60ceaf202ec9643be7d05cfddd334840ec58c54cda64242d743e41d AS build
WORKDIR /src
COPY app.py index.html ./
COPY tests/unit.py tests/unit.py
RUN python -m unittest discover -s tests -p unit.py && python -m py_compile app.py
FROM python:3.15-slim@sha256:b70a7fb3e60ceaf202ec9643be7d05cfddd334840ec58c54cda64242d743e41d
WORKDIR /srv
COPY --from=build --chmod=0644 /src/app.py /src/index.html ./
USER 10001:10001
EXPOSE 8080
CMD ["python","-B","app.py"]
