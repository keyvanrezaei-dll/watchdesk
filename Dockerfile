FROM python:3.12-slim@sha256:5b5fe805d367f8f5a359ded6ab2652b7f9a206453ee6ee789c0045ba6ec15016 AS build
WORKDIR /src
COPY app.py index.html ./
COPY assets/branding/banner.png assets/branding/favicon.png ./assets/branding/
COPY tests/unit.py tests/unit.py
RUN python -m unittest discover -s tests -p unit.py && python -m py_compile app.py
FROM python:3.12-slim@sha256:5b5fe805d367f8f5a359ded6ab2652b7f9a206453ee6ee789c0045ba6ec15016
WORKDIR /srv
COPY --from=build --chmod=0644 /src/app.py /src/index.html ./
COPY --from=build /src/assets ./assets
USER 10001:10001
EXPOSE 8080
CMD ["python","-B","app.py"]
